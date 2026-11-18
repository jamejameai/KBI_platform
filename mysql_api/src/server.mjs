import crypto from 'node:crypto';
import fsSync from 'node:fs';
import fs from 'node:fs/promises';
import http from 'node:http';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import mysql from 'mysql2/promise';
import { WebSocketServer } from 'ws';

import {
  KbiError,
  buildPublicMenuPayload,
  canTransition,
  isValidKey,
  isValidTableId,
  normalizePhone,
  orderToJson,
  phnomPenhDate,
  priceLines,
  randomHex,
  randomIdUrlSafe,
  sha256Buf,
  validateMenu,
  validateTables,
} from './logic.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const DEFAULT_WEB_ROOT = fsSync.existsSync(path.resolve(__dirname, '..', 'web_menu'))
  ? path.resolve(__dirname, '..', 'web_menu')
  : path.resolve(__dirname, '..', '..', 'web_menu');

const STATIC_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
};

const ALLOWED_IMAGE_MIMES = new Set(['image/jpeg', 'image/png', 'image/webp']);
const MAX_IMAGE_BYTES = 2_500_000;
const KBI_AI_URL = (process.env.KBI_AI_URL || 'http://127.0.0.1:8765').trim().replace(/\/+$/, '');

function proxyToAiStudio(req, res, targetPath) {
  return new Promise((resolve) => {
    let target;
    try {
      target = new URL(targetPath, KBI_AI_URL);
    } catch {
      sendJson(res, 502, { error: 'invalid_ai_url' });
      return resolve();
    }
    const headers = { ...req.headers, host: target.host };
    const proxyReq = http.request(
      target,
      {
        method: req.method,
        headers,
      },
      (proxyRes) => {
        setCommonHeaders(res);
        res.writeHead(proxyRes.statusCode || 200, {
          'Content-Type': proxyRes.headers['content-type'] || 'application/json',
        });
        proxyRes.pipe(res);
        proxyRes.on('end', resolve);
      },
    );
    proxyReq.on('error', (err) => {
      sendJson(res, 502, { error: 'ai_studio_unavailable', detail: String(err?.message || err) });
      resolve();
    });
    req.pipe(proxyReq);
  });
}

function setCommonHeaders(res) {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'DENY');
  res.setHeader('Referrer-Policy', 'no-referrer');
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization, apikey');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PATCH, OPTIONS');
}

function sendJson(res, status, data) {
  setCommonHeaders(res);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
  });
  res.end(JSON.stringify(data));
}

async function readJsonBody(req, limitBytes = 2_500_000) {
  const chunks = [];
  let size = 0;
  for await (const chunk of req) {
    size += chunk.length;
    if (size > limitBytes) throw new KbiError('invalidMenu', 413);
    chunks.push(chunk);
  }
  const raw = Buffer.concat(chunks).toString('utf8').trim();
  if (!raw) return {};
  try {
    const parsed = JSON.parse(raw);
    if (parsed === null || typeof parsed !== 'object' || Array.isArray(parsed)) {
      throw new KbiError('invalidKey', 400);
    }
    return parsed;
  } catch (err) {
    if (err instanceof KbiError) throw err;
    throw new KbiError('invalidKey', 400);
  }
}

function shopToJson(s) {
  return {
    publicId: s.public_id,
    name: s.name,
    orderingOpen: Boolean(s.ordering_open),
    khrPerUsd: s.khr_per_usd,
    webhookUrl: s.webhook_url || null,
  };
}

function receiptToJson(o, duplicate) {
  return {
    number: o.number,
    trackingToken: o.tracking_token,
    status: o.status,
    totalCents: Number(o.total_cents),
    duplicate: Boolean(duplicate),
  };
}

async function nextOrderNumber(conn, shopId, day) {
  await conn.query(
    `INSERT INTO shop_day_counters (shop_id, business_day, last_number)
     VALUES (?, ?, 1)
     ON DUPLICATE KEY UPDATE last_number = last_number + 1`,
    [shopId, day],
  );
  const [rows] = await conn.query(
    'SELECT last_number FROM shop_day_counters WHERE shop_id = ? AND business_day = ? FOR UPDATE',
    [shopId, day],
  );
  return rows[0].last_number;
}

async function fetchEventsMap(connOrPool, orderIds) {
  const map = new Map();
  if (orderIds.length === 0) return map;
  const placeholders = orderIds.map(() => '?').join(',');
  const [rows] = await connOrPool.query(
    `SELECT order_id, status, at FROM order_events WHERE order_id IN (${placeholders}) ORDER BY id ASC`,
    orderIds,
  );
  for (const r of rows) {
    if (!map.has(r.order_id)) map.set(r.order_id, []);
    map.get(r.order_id).push(r);
  }
  return map;
}

async function withTransaction(pool, fn) {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const result = await fn(conn);
    await conn.commit();
    return result;
  } catch (err) {
    try {
      await conn.rollback();
    } catch {
      // Ignore rollback errors after failed connection/query.
    }
    throw err;
  } finally {
    conn.release();
  }
}

export function createPoolFromEnv() {
  return mysql.createPool({
    host: process.env.MYSQL_HOST || '127.0.0.1',
    port: Number(process.env.MYSQL_PORT || 3308),
    user: process.env.MYSQL_USER || 'angkor',
    password: process.env.MYSQL_PASSWORD || 'angkor_dev_pass',
    database: process.env.MYSQL_DATABASE || 'kbi_menu',
    charset: 'utf8mb4',
    timezone: 'Z',
    waitForConnections: true,
    connectionLimit: 10,
  });
}

export function createKbiServer({
  pool,
  webRoot = DEFAULT_WEB_ROOT,
  onOtpGenerated,
} = {}) {
  const ownerSockets = new Map(); // ownerId -> Set<WebSocket>

  function notifyOwner(ownerId, payload = { type: 'order_changed' }) {
    const set = ownerSockets.get(ownerId);
    if (!set) return;
    const msg = JSON.stringify(payload);
    for (const ws of set) {
      if (ws.readyState === 1) ws.send(msg);
    }
  }

  function dispatchWebhook(webhookUrl, payload) {
    if (!webhookUrl) return;
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 6000);
    fetch(webhookUrl, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'User-Agent': 'KBI-Menu-Webhook/1.0',
        'X-KBI-Event': payload.event || 'order.created',
      },
      body: JSON.stringify(payload),
      signal: controller.signal,
    })
      .catch((err) => {
        console.warn(`[KBI Webhook Error] ${webhookUrl}: ${err?.message || err}`);
      })
      .finally(() => clearTimeout(timeout));
  }

  async function requireAuth(req) {
    const auth = req.headers.authorization || '';
    const m = /^Bearer\s+(.+)$/i.exec(auth);
    if (!m) throw new KbiError('notAuthorized', 401);
    const tokenHash = sha256Buf(m[1].trim());
    const [rows] = await pool.query(
      'SELECT owner_id, email FROM sessions WHERE token_hash = ? AND expires_at > UTC_TIMESTAMP(3) LIMIT 1',
      [tokenHash],
    );
    if (rows.length === 0) throw new KbiError('notAuthorized', 401);
    return { ownerId: rows[0].owner_id, email: rows[0].email, tokenHash };
  }

  async function findOwnerShop(connOrPool, ownerId) {
    const [rows] = await connOrPool.query(
      'SELECT * FROM shops WHERE owner_id = ? LIMIT 1',
      [ownerId],
    );
    return rows[0] || null;
  }

  async function handleRpc(fn, body) {
    if (fn === 'get_public_menu') {
      const publicId = String(body.p_public_id || '');
      const tableToken = body.p_table_token ? String(body.p_table_token) : '';
      const [shops] = await pool.query('SELECT * FROM shops WHERE public_id = ? LIMIT 1', [publicId]);
      if (shops.length === 0) throw new KbiError('shopNotFound');
      const shop = shops[0];
      const [menus] = await pool.query('SELECT menu FROM shop_menus WHERE shop_id = ? LIMIT 1', [shop.id]);
      if (menus.length === 0) throw new KbiError('menuNotPublished');
      const menu = typeof menus[0].menu === 'string' ? JSON.parse(menus[0].menu) : menus[0].menu;
      let table = null;
      if (tableToken) {
        const [tables] = await pool.query(
          'SELECT name, active FROM shop_tables WHERE shop_id = ? AND token_hash = ? LIMIT 1',
          [shop.id, sha256Buf(tableToken)],
        );
        table = tables[0] || null;
      }
      return buildPublicMenuPayload({ shop, menu, table, hasToken: Boolean(tableToken) });
    }

    if (fn === 'place_order') {
      const publicId = String(body.p_public_id || '');
      const key = body.p_idempotency_key;
      const lines = body.p_lines;
      const tableToken = body.p_table_token ? String(body.p_table_token) : '';
      const note = String(body.p_note ?? '');
      const customerName = String(body.p_customer_name ?? '');
      const phone = normalizePhone(body.p_customer_phone ?? '');

      const [shops] = await pool.query('SELECT * FROM shops WHERE public_id = ? LIMIT 1', [publicId]);
      if (shops.length === 0) throw new KbiError('shopNotFound');
      const shop = shops[0];
      if (!isValidKey(key)) throw new KbiError('invalidKey');

      const [existing] = await pool.query(
        'SELECT * FROM orders WHERE shop_id = ? AND idempotency_key = ? LIMIT 1',
        [shop.id, key],
      );
      if (existing.length > 0) return receiptToJson(existing[0], true);

      if (!shop.ordering_open) throw new KbiError('orderingClosed');
      if (note.length > 200 || customerName.length > 60) throw new KbiError('noteTooLong');

      const [menus] = await pool.query('SELECT menu FROM shop_menus WHERE shop_id = ? LIMIT 1', [shop.id]);
      if (menus.length === 0) throw new KbiError('menuNotPublished');
      const menu = typeof menus[0].menu === 'string' ? JSON.parse(menus[0].menu) : menus[0].menu;

      let table = null;
      let source;
      if (tableToken) {
        source = 'tableQr';
        const [tables] = await pool.query(
          'SELECT * FROM shop_tables WHERE shop_id = ? AND token_hash = ? LIMIT 1',
          [shop.id, sha256Buf(tableToken)],
        );
        if (tables.length === 0) throw new KbiError('tableInvalid');
        table = tables[0];
        if (!table.active) throw new KbiError('tableInactive');
      } else {
        source = 'online';
        if (customerName.trim().length === 0) throw new KbiError('nameRequired');
      }

      const priced = priceLines(menu, lines);
      const lockName = `kbi:${shop.id}:${table ? table.id : 'online'}`;

      const result = await withTransaction(pool, async (conn) => {
        const [lockRows] = await conn.query('SELECT GET_LOCK(?, 5) AS acquired', [lockName]);
        if (lockRows[0]?.acquired !== 1) throw new KbiError('network', 503);
        try {
          const [dup] = await conn.query(
            'SELECT * FROM orders WHERE shop_id = ? AND idempotency_key = ? LIMIT 1',
            [shop.id, key],
          );
          if (dup.length > 0) return receiptToJson(dup[0], true);

          if (source === 'tableQr') {
            const [cnt] = await conn.query(
              `SELECT COUNT(*) AS c FROM orders
               WHERE shop_id = ? AND table_id = ? AND source = 'tableQr'
                 AND created_at > DATE_SUB(UTC_TIMESTAMP(3), INTERVAL 10 MINUTE)`,
              [shop.id, table.id],
            );
            if (cnt[0].c >= shop.max_qr_orders_per_window) throw new KbiError('rateLimited');
          } else {
            const [cnt] = await conn.query(
              `SELECT COUNT(*) AS c FROM orders
               WHERE shop_id = ? AND source = 'online'
                 AND created_at > DATE_SUB(UTC_TIMESTAMP(3), INTERVAL 10 MINUTE)`,
              [shop.id],
            );
            if (cnt[0].c >= shop.max_online_orders_per_window) throw new KbiError('rateLimited');
          }

          const day = phnomPenhDate();
          const number = await nextOrderNumber(conn, shop.id, day);
          const orderId = crypto.randomUUID();
          const trackingToken = randomHex(16);
          const fulfillment = source === 'tableQr' ? 'dineIn' : 'takeaway';

          await conn.query(
            `INSERT INTO orders (
              id, shop_id, number, business_day, source, fulfillment,
              table_id, table_name, \`lines\`, total_cents, note, customer_name,
              customer_phone, status, payment_status, idempotency_key, tracking_token,
              created_at, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'newOrder', 'unpaid', ?, ?, UTC_TIMESTAMP(3), UTC_TIMESTAMP(3))`,
            [
              orderId,
              shop.id,
              number,
              day,
              source,
              fulfillment,
              table ? table.id : null,
              table ? table.name : null,
              JSON.stringify(priced.lines),
              priced.total,
              note.trim(),
              customerName.trim(),
              phone,
              key,
              trackingToken,
            ],
          );
          await conn.query(
            'INSERT INTO order_events (order_id, shop_id, status, actor, at) VALUES (?, ?, ?, NULL, UTC_TIMESTAMP(3))',
            [orderId, shop.id, 'newOrder'],
          );
          const [created] = await conn.query('SELECT * FROM orders WHERE id = ?', [orderId]);
          return { receipt: receiptToJson(created[0], false), order: created[0], notify: true };
        } finally {
          await conn.query('SELECT RELEASE_LOCK(?)', [lockName]).catch(() => { });
        }
      });

      if (result.notify) {
        notifyOwner(shop.owner_id, {
          type: 'order_changed',
          order: {
            id: result.order.id,
            number: result.order.number,
            source: result.order.source,
            fulfillment: result.order.fulfillment,
            tableName: result.order.table_name,
            totalCents: Number(result.order.total_cents),
          },
        });
        if (shop.webhook_url) {
          const rawLines =
            typeof result.order.lines === 'string'
              ? JSON.parse(result.order.lines)
              : result.order.lines;
          dispatchWebhook(shop.webhook_url, {
            event: 'order.created',
            timestamp: new Date().toISOString(),
            shop: { publicId: shop.public_id, name: shop.name },
            order: {
              id: result.order.id,
              number: result.order.number,
              source: result.order.source,
              fulfillment: result.order.fulfillment,
              tableName: result.order.table_name,
              customerName: result.order.customer_name,
              customerPhone: result.order.customer_phone,
              totalCents: Number(result.order.total_cents),
              note: result.order.note,
              status: result.order.status,
              createdAt: new Date(result.order.created_at).toISOString(),
              lines: rawLines,
            },
          });
        }
        return result.receipt;
      }
      return result;
    }

    if (fn === 'get_order_status') {
      const token = String(body.p_tracking_token || '');
      if (!/^[0-9a-f]{32}$/.test(token)) return null;
      const [rows] = await pool.query(
        `SELECT o.*, s.name AS shop_name
         FROM orders o JOIN shops s ON s.id = o.shop_id
         WHERE o.tracking_token = ? LIMIT 1`,
        [token],
      );
      if (rows.length === 0) return null;
      const o = rows[0];
      const rawLines = typeof o.lines === 'string' ? JSON.parse(o.lines) : o.lines;
      return {
        shopName: o.shop_name,
        number: o.number,
        status: o.status,
        fulfillment: o.fulfillment,
        tableName: o.table_name,
        totalCents: Number(o.total_cents),
        createdAt: new Date(o.created_at).toISOString(),
        updatedAt: new Date(o.updated_at).toISOString(),
        lines: rawLines.map((l) => ({
          name: l.name,
          quantity: l.quantity,
          options: (l.options || []).map((op) => op.choiceName),
          note: l.note || '',
        })),
      };
    }

    throw new KbiError('unknown', 404);
  }

  async function handleStatic(reqPath, res, headOnly = false) {
    if (reqPath === '/config.js') {
      setCommonHeaders(res);
      res.writeHead(200, {
        'Content-Type': 'text/javascript; charset=utf-8',
        'Cache-Control': 'no-store',
      });
      res.end(
        headOnly
          ? undefined
          : "window.KBI_CONFIG = { supabaseUrl: window.location.origin, anonKey: 'kbi-mysql-public' };\n",
      );
      return;
    }

    let p = reqPath;
    if (p === '/' || p.startsWith('/m/') || p.startsWith('/o/')) p = '/index.html';
    const file = path.normalize(path.join(webRoot, p));
    const ext = path.extname(file);
    if (!file.startsWith(webRoot) || !STATIC_TYPES[ext]) {
      res.writeHead(404).end();
      return;
    }
    try {
      const body = await fs.readFile(file);
      setCommonHeaders(res);
      res.writeHead(200, {
        'Content-Type': STATIC_TYPES[ext],
        'Cache-Control': 'no-store',
      });
      res.end(headOnly ? undefined : body);
    } catch {
      res.writeHead(404).end();
    }
  }

  const server = http.createServer(async (req, res) => {
    try {
      if (req.method === 'OPTIONS') {
        setCommonHeaders(res);
        res.writeHead(204).end();
        return;
      }

      const url = new URL(req.url, 'http://localhost');
      const pathname = decodeURIComponent(url.pathname);

      if (req.method === 'GET' && pathname === '/health') {
        await pool.query('SELECT 1');
        sendJson(res, 200, { ok: true, db: 'mysql' });
        return;
      }

      // Proxy to Python AI Studio if available (supports /v1/clean-product and /v1/ai/health)
      if (
        (pathname === '/v1/clean-product' || pathname === '/api/ai/clean-product' || pathname === '/clean-product') &&
        req.method === 'POST'
      ) {
        await proxyToAiStudio(req, res, '/v1/clean-product');
        return;
      }

      if (req.method === 'GET' && (pathname === '/v1/ai/health' || pathname === '/api/ai/health')) {
        await proxyToAiStudio(req, res, '/health');
        return;
      }

      if (
        req.method === 'GET' &&
        (pathname === '/v1/developer' || pathname === '/api/developer' || pathname === '/developer')
      ) {
        await proxyToAiStudio(req, res, '/v1/developer');
        return;
      }

      // Public RPC compatibility layer for web_menu/app.js
      if (req.method === 'POST' && pathname.startsWith('/rest/v1/rpc/')) {
        const fn = pathname.slice('/rest/v1/rpc/'.length);
        const body = await readJsonBody(req);
        try {
          const result = await handleRpc(fn, body);
          sendJson(res, 200, result);
        } catch (e) {
          if (e instanceof KbiError) {
            sendJson(res, e.status, { message: e.message, code: e.code });
          } else {
            console.error('[KBI RPC error]', e);
            sendJson(res, 500, { message: 'unknown' });
          }
        }
        return;
      }

      // Owner Auth
      if (req.method === 'POST' && pathname === '/api/auth/send-code') {
        const body = await readJsonBody(req);
        const email = String(body.email || '').trim().toLowerCase();
        if (!email || !email.includes('@') || !email.includes('.')) {
          throw new KbiError('auth', 400);
        }
        const code = String(crypto.randomInt(0, 1_000_000)).padStart(6, '0');
        await pool.query(
          'INSERT INTO auth_codes (email, code_hash, expires_at) VALUES (?, ?, DATE_ADD(UTC_TIMESTAMP(3), INTERVAL 15 MINUTE))',
          [email, sha256Buf(code)],
        );
        console.log(`[KBI OTP] ${email} -> ${code}`);
        onOtpGenerated?.(email, code);
        sendJson(res, 200, { ok: true });
        return;
      }

      if (req.method === 'POST' && pathname === '/api/auth/verify-code') {
        const body = await readJsonBody(req);
        const email = String(body.email || '').trim().toLowerCase();
        const code = String(body.code || '').trim();
        if (!email || !/^\d{6}$/.test(code)) {
          throw new KbiError('auth', 401);
        }

        const [codes] = await pool.query(
          `SELECT * FROM auth_codes
           WHERE email = ? AND used = 0 AND expires_at > UTC_TIMESTAMP(3)
           ORDER BY id DESC LIMIT 1`,
          [email],
        );
        if (codes.length === 0) throw new KbiError('auth', 401);
        const row = codes[0];
        if (row.attempts >= 5) throw new KbiError('auth', 401);

        await pool.query('UPDATE auth_codes SET attempts = attempts + 1 WHERE id = ?', [row.id]);
        const expected = Buffer.from(row.code_hash);
        const actual = sha256Buf(code);
        if (expected.length !== actual.length || !crypto.timingSafeEqual(expected, actual)) {
          throw new KbiError('auth', 401);
        }

        const session = await withTransaction(pool, async (conn) => {
          await conn.query('UPDATE auth_codes SET used = 1 WHERE id = ?', [row.id]);

          let [owners] = await conn.query('SELECT id FROM owners WHERE email = ? LIMIT 1', [email]);
          let ownerId;
          if (owners.length === 0) {
            ownerId = crypto.randomUUID();
            await conn.query('INSERT INTO owners (id, email) VALUES (?, ?)', [ownerId, email]);
          } else {
            ownerId = owners[0].id;
          }

          const rawToken = randomIdUrlSafe(32);
          await conn.query(
            'INSERT INTO sessions (token_hash, owner_id, email, expires_at) VALUES (?, ?, ?, DATE_ADD(UTC_TIMESTAMP(3), INTERVAL 30 DAY))',
            [sha256Buf(rawToken), ownerId, email],
          );
          return { token: rawToken, email };
        });

        sendJson(res, 200, session);
        return;
      }

      if (req.method === 'POST' && pathname === '/api/auth/sign-out') {
        const auth = await requireAuth(req);
        await pool.query('DELETE FROM sessions WHERE token_hash = ?', [auth.tokenHash]);
        sendJson(res, 200, { ok: true });
        return;
      }

      // Owner shop
      if (req.method === 'POST' && pathname === '/api/owner/shop') {
        const auth = await requireAuth(req);
        const body = await readJsonBody(req);
        const name = String(body.name || '').trim().slice(0, 120);
        const shop = await withTransaction(pool, async (conn) => {
          const existing = await findOwnerShop(conn, auth.ownerId);
          if (existing) return existing;
          const id = crypto.randomUUID();
          const publicId = randomIdUrlSafe(9);
          await conn.query(
            'INSERT INTO shops (id, owner_id, public_id, name) VALUES (?, ?, ?, ?)',
            [id, auth.ownerId, publicId, name],
          );
          return findOwnerShop(conn, auth.ownerId);
        });
        sendJson(res, 200, shopToJson(shop));
        return;
      }

      if (req.method === 'PATCH' && pathname === '/api/owner/shop') {
        const auth = await requireAuth(req);
        const body = await readJsonBody(req);
        const shop = await findOwnerShop(pool, auth.ownerId);
        if (!shop) throw new KbiError('notAuthorized', 403);
        let name = shop.name;
        if (body.name !== undefined) {
          if (typeof body.name !== 'string' || body.name.length > 120) throw new KbiError('invalidKey', 400);
          name = body.name.trim();
        }
        let orderingOpen = shop.ordering_open;
        if (body.orderingOpen !== undefined) {
          if (typeof body.orderingOpen !== 'boolean') throw new KbiError('invalidKey', 400);
          orderingOpen = body.orderingOpen ? 1 : 0;
        }
        let khrPerUsd = shop.khr_per_usd;
        if (body.khrPerUsd !== undefined) {
          if (!Number.isInteger(body.khrPerUsd) || body.khrPerUsd < 1000 || body.khrPerUsd > 10000) throw new KbiError('invalidKey', 400);
          khrPerUsd = body.khrPerUsd;
        }
        let webhookUrl = shop.webhook_url;
        if (body.webhookUrl !== undefined) {
          if (body.webhookUrl === null || String(body.webhookUrl).trim() === '') {
            webhookUrl = null;
          } else {
            const rawUrl = String(body.webhookUrl).trim();
            if (!/^https?:\/\//i.test(rawUrl)) {
              throw new KbiError('invalidKey', 400);
            }
            webhookUrl = rawUrl.slice(0, 500);
          }
        }
        await pool.query(
          'UPDATE shops SET name = ?, ordering_open = ?, khr_per_usd = ?, webhook_url = ?, updated_at = UTC_TIMESTAMP(3) WHERE id = ?',
          [name, orderingOpen, khrPerUsd, webhookUrl, shop.id],
        );
        const updated = await findOwnerShop(pool, auth.ownerId);
        sendJson(res, 200, shopToJson(updated));
        return;
      }

      // Owner webhook test endpoint
      if (req.method === 'POST' && pathname === '/api/owner/webhook/test') {
        const auth = await requireAuth(req);
        const shop = await findOwnerShop(pool, auth.ownerId);
        if (!shop) throw new KbiError('notAuthorized', 403);
        const body = await readJsonBody(req);
        const targetUrl = String(body.url || shop.webhook_url || '').trim();
        if (!targetUrl || !/^https?:\/\//i.test(targetUrl)) {
          throw new KbiError('invalidKey', 400);
        }
        const testPayload = {
          event: 'webhook.test',
          timestamp: new Date().toISOString(),
          shop: {
            publicId: shop.public_id,
            name: shop.name,
          },
          message: 'KBI Digital Menu Webhook Test Ping',
        };
        const start = Date.now();
        try {
          const controller = new AbortController();
          const timeout = setTimeout(() => controller.abort(), 6000);
          const resp = await fetch(targetUrl, {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
              'User-Agent': 'KBI-Menu-Webhook/1.0',
              'X-KBI-Event': 'webhook.test',
            },
            body: JSON.stringify(testPayload),
            signal: controller.signal,
          });
          clearTimeout(timeout);
          const text = await resp.text().catch(() => '');
          const durationMs = Date.now() - start;
          sendJson(res, 200, {
            ok: resp.ok,
            status: resp.status,
            durationMs,
            snippet: text.slice(0, 200),
          });
        } catch (err) {
          const durationMs = Date.now() - start;
          sendJson(res, 200, {
            ok: false,
            status: 0,
            durationMs,
            error: String(err?.message || err),
          });
        }
        return;
      }

      // Owner image upload (base64 JPEG/PNG/WebP up to 2.5 MB, deduplicated by SHA-256)
      if (req.method === 'POST' && pathname === '/api/owner/images') {
        const auth = await requireAuth(req);
        const body = await readJsonBody(req, 4_000_000);
        const mime = String(body.mime || 'image/jpeg').toLowerCase().trim();
        if (!ALLOWED_IMAGE_MIMES.has(mime)) {
          throw new KbiError('invalidMenu', 400);
        }
        const b64 = String(body.dataBase64 || '').trim();
        if (!b64) throw new KbiError('invalidMenu', 400);
        const buf = Buffer.from(b64, 'base64');
        if (buf.length === 0 || buf.length > MAX_IMAGE_BYTES) {
          throw new KbiError('invalidMenu', 413);
        }
        const shop = await findOwnerShop(pool, auth.ownerId);
        if (!shop) throw new KbiError('notAuthorized', 403);
        const id = crypto.createHash('sha256').update(buf).digest('hex');
        await pool.query(
          'INSERT IGNORE INTO shop_images (id, shop_id, mime, data) VALUES (?, ?, ?, ?)',
          [id, shop.id, mime, buf],
        );
        sendJson(res, 200, { imageUrl: `/api/images/${id}` });
        return;
      }

      // Public image fetch
      if ((req.method === 'GET' || req.method === 'HEAD') && pathname.startsWith('/api/images/')) {
        const id = pathname.slice('/api/images/'.length);
        if (!/^[0-9a-f]{64}$/.test(id)) {
          res.writeHead(404).end();
          return;
        }
        const [rows] = await pool.query(
          'SELECT mime, data FROM shop_images WHERE id = ? LIMIT 1',
          [id],
        );
        if (rows.length === 0) {
          res.writeHead(404).end();
          return;
        }
        const { mime, data } = rows[0];
        setCommonHeaders(res);
        res.writeHead(200, {
          'Content-Type': mime,
          'Content-Length': data.length,
          'Cache-Control': 'public, max-age=31536000, immutable',
        });
        res.end(req.method === 'HEAD' ? undefined : data);
        return;
      }

      // Owner publish menu & tables
      if (req.method === 'POST' && pathname === '/api/owner/publish') {
        const auth = await requireAuth(req);
        const body = await readJsonBody(req);
        validateMenu(body.menu);
        validateTables(body.tables);

        const resData = await withTransaction(pool, async (conn) => {
          const shop = await findOwnerShop(conn, auth.ownerId);
          if (!shop) throw new KbiError('notAuthorized', 403);

          await conn.query('DELETE FROM shop_tables WHERE shop_id = ?', [shop.id]);
          for (const t of body.tables) {
            await conn.query(
              'INSERT INTO shop_tables (shop_id, id, name, active, token_hash) VALUES (?, ?, ?, ?, ?)',
              [shop.id, t.id, t.name, t.active ? 1 : 0, sha256Buf(t.qrToken)],
            );
          }

          const cleanMenu = {
            categories: body.menu.categories,
            items: body.menu.items,
          };
          const [existing] = await conn.query(
            'SELECT version FROM shop_menus WHERE shop_id = ? FOR UPDATE',
            [shop.id],
          );
          let version = 1;
          if (existing.length === 0) {
            await conn.query(
              'INSERT INTO shop_menus (shop_id, menu, version, published_at) VALUES (?, ?, 1, UTC_TIMESTAMP(3))',
              [shop.id, JSON.stringify(cleanMenu)],
            );
          } else {
            version = existing[0].version + 1;
            await conn.query(
              'UPDATE shop_menus SET menu = ?, version = ?, published_at = UTC_TIMESTAMP(3) WHERE shop_id = ?',
              [JSON.stringify(cleanMenu), version, shop.id],
            );
          }
          return { version };
        });
        sendJson(res, 200, resData);
        return;
      }

      // Owner orders fetch
      if (req.method === 'GET' && pathname === '/api/owner/orders') {
        const auth = await requireAuth(req);
        const shop = await findOwnerShop(pool, auth.ownerId);
        if (!shop) {
          sendJson(res, 200, []);
          return;
        }
        const sinceRaw = url.searchParams.get('since');
        const sinceDate = sinceRaw
          ? new Date(sinceRaw)
          : new Date(Date.now() - 24 * 60 * 60 * 1000);
        if (Number.isNaN(sinceDate.getTime())) throw new KbiError('invalidKey', 400);

        const [orders] = await pool.query(
          `SELECT * FROM (
             SELECT * FROM orders
             WHERE shop_id = ?
               AND (status NOT IN ('completed', 'rejected', 'cancelled') OR updated_at > ?)
             ORDER BY created_at DESC
             LIMIT 300
           ) sub ORDER BY created_at ASC`,
          [shop.id, sinceDate],
        );
        const eventsMap = await fetchEventsMap(
          pool,
          orders.map((o) => o.id),
        );
        sendJson(
          res,
          200,
          orders.map((o) => orderToJson(o, eventsMap.get(o.id))),
        );
        return;
      }

      // Owner place staff order
      if (req.method === 'POST' && pathname === '/api/owner/orders') {
        const auth = await requireAuth(req);
        const body = await readJsonBody(req);
        const key = body.idempotencyKey;
        const lines = body.lines;
        const fulfillment = body.fulfillment || 'takeaway';
        const tableId = body.tableId ?? null;
        const note = String(body.note ?? '');
        const customerName = String(body.customerName ?? '');

        if (!isValidKey(key)) throw new KbiError('invalidKey');
        if (fulfillment !== 'dineIn' && fulfillment !== 'takeaway') throw new KbiError('invalidKey');
        if (note.length > 200 || customerName.length > 60) throw new KbiError('noteTooLong');

        const result = await withTransaction(pool, async (conn) => {
          const shop = await findOwnerShop(conn, auth.ownerId);
          if (!shop) throw new KbiError('notAuthorized', 403);

          const [dup] = await conn.query(
            'SELECT * FROM orders WHERE shop_id = ? AND idempotency_key = ? LIMIT 1',
            [shop.id, key],
          );
          if (dup.length > 0) {
            const events = await fetchEventsMap(conn, [dup[0].id]);
            return {
              json: { ...orderToJson(dup[0], events.get(dup[0].id)), duplicate: true },
              notify: false,
            };
          }

          if (!shop.ordering_open) throw new KbiError('orderingClosed');
          const [menus] = await conn.query('SELECT menu FROM shop_menus WHERE shop_id = ? LIMIT 1', [shop.id]);
          if (menus.length === 0) throw new KbiError('menuNotPublished');
          const menu = typeof menus[0].menu === 'string' ? JSON.parse(menus[0].menu) : menus[0].menu;

          let table = null;
          if (tableId != null) {
            if (!isValidTableId(tableId)) throw new KbiError('tableInvalid');
            const [tables] = await conn.query(
              'SELECT * FROM shop_tables WHERE shop_id = ? AND id = ? LIMIT 1',
              [shop.id, tableId],
            );
            if (tables.length === 0) throw new KbiError('tableInvalid');
            table = tables[0];
            if (!table.active) throw new KbiError('tableInactive');
          }

          const priced = priceLines(menu, lines);
          const day = phnomPenhDate();
          const number = await nextOrderNumber(conn, shop.id, day);
          const orderId = crypto.randomUUID();
          const trackingToken = randomHex(16);

          await conn.query(
            `INSERT INTO orders (
              id, shop_id, number, business_day, source, fulfillment,
              table_id, table_name, \`lines\`, total_cents, note, customer_name,
              customer_phone, status, payment_status, idempotency_key, tracking_token,
              created_at, updated_at
            ) VALUES (?, ?, ?, ?, 'staff', ?, ?, ?, ?, ?, ?, ?, '', 'accepted', 'unpaid', ?, ?, UTC_TIMESTAMP(3), UTC_TIMESTAMP(3))`,
            [
              orderId,
              shop.id,
              number,
              day,
              fulfillment,
              table ? table.id : null,
              table ? table.name : null,
              JSON.stringify(priced.lines),
              priced.total,
              note.trim(),
              customerName.trim(),
              key,
              trackingToken,
            ],
          );
          await conn.query(
            'INSERT INTO order_events (order_id, shop_id, status, actor, at) VALUES (?, ?, ?, ?, UTC_TIMESTAMP(3)), (?, ?, ?, ?, UTC_TIMESTAMP(3))',
            [orderId, shop.id, 'newOrder', auth.ownerId, orderId, shop.id, 'accepted', auth.ownerId],
          );
          const [created] = await conn.query('SELECT * FROM orders WHERE id = ?', [orderId]);
          const events = await fetchEventsMap(conn, [orderId]);
          return {
            json: { ...orderToJson(created[0], events.get(orderId)), duplicate: false },
            notify: true,
          };
        });

        if (result.notify) {
          notifyOwner(auth.ownerId, {
            type: 'order_changed',
            order: {
              id: result.json.id,
              number: result.json.number,
              source: result.json.source,
              fulfillment: result.json.fulfillment,
              tableName: result.json.tableName,
              totalCents: result.json.totalCents,
            },
          });
          const shop = await findOwnerShop(pool, auth.ownerId);
          if (shop?.webhook_url) {
            dispatchWebhook(shop.webhook_url, {
              event: 'order.created',
              timestamp: new Date().toISOString(),
              shop: { publicId: shop.public_id, name: shop.name },
              order: result.json,
            });
          }
        }
        sendJson(res, 200, result.json);
        return;
      }

      // Owner update order status
      if (
        req.method === 'POST' &&
        pathname.startsWith('/api/owner/orders/') &&
        pathname.endsWith('/status')
      ) {
        const auth = await requireAuth(req);
        const orderId = pathname.slice('/api/owner/orders/'.length, -'/status'.length);
        const body = await readJsonBody(req);
        const status = String(body.status || '');
        const paymentMethod = body.paymentMethod == null ? null : String(body.paymentMethod);

        const updatedJson = await withTransaction(pool, async (conn) => {
          const shop = await findOwnerShop(conn, auth.ownerId);
          if (!shop) throw new KbiError('notAuthorized', 403);
          const [rows] = await conn.query(
            'SELECT * FROM orders WHERE id = ? AND shop_id = ? FOR UPDATE',
            [orderId, shop.id],
          );
          if (rows.length === 0) throw new KbiError('notAuthorized', 403);
          const order = rows[0];
          if (!canTransition(order.status, status, order.fulfillment)) {
            throw new KbiError('invalidTransition');
          }
          if (
            status === 'completed' &&
            paymentMethod !== 'cash' &&
            paymentMethod !== 'khqrCheckedByStaff'
          ) {
            throw new KbiError('paymentMethodRequired');
          }

          await conn.query(
            `UPDATE orders SET
               status = ?,
               payment_status = CASE WHEN ? = 'completed' THEN 'paid' ELSE payment_status END,
               payment_method = CASE WHEN ? = 'completed' THEN ? ELSE payment_method END,
               updated_at = UTC_TIMESTAMP(3)
             WHERE id = ?`,
            [status, status, status, paymentMethod, order.id],
          );
          await conn.query(
            'INSERT INTO order_events (order_id, shop_id, status, actor, at) VALUES (?, ?, ?, ?, UTC_TIMESTAMP(3))',
            [order.id, order.shop_id, status, auth.ownerId],
          );
          const [fresh] = await conn.query('SELECT * FROM orders WHERE id = ?', [order.id]);
          const events = await fetchEventsMap(conn, [order.id]);
          return orderToJson(fresh[0], events.get(order.id));
        });

        notifyOwner(auth.ownerId);
        sendJson(res, 200, updatedJson);
        return;
      }

      if (req.method === 'GET' || req.method === 'HEAD') {
        await handleStatic(pathname, res, req.method === 'HEAD');
        return;
      }

      sendJson(res, 404, { code: 'unknown', message: 'Not found' });
    } catch (e) {
      if (e instanceof KbiError) {
        sendJson(res, e.status, { code: e.code, message: e.message });
      } else {
        console.error('[KBI API error]', e);
        sendJson(res, 500, { code: 'unknown', message: 'Server error' });
      }
    }
  });

  const wss = new WebSocketServer({ noServer: true });
  server.on('upgrade', async (req, socket, head) => {
    try {
      const url = new URL(req.url, 'http://localhost');
      if (url.pathname !== '/api/owner/ws') {
        socket.destroy();
        return;
      }
      const header = req.headers.authorization || '';
      const m = /^Bearer\s+(.+)$/i.exec(header);
      const token = (m ? m[1] : url.searchParams.get('token') || '').trim();
      if (!token) {
        socket.write('HTTP/1.1 401 Unauthorized\r\n\r\n');
        socket.destroy();
        return;
      }
      const [rows] = await pool.query(
        'SELECT owner_id FROM sessions WHERE token_hash = ? AND expires_at > UTC_TIMESTAMP(3) LIMIT 1',
        [sha256Buf(token)],
      );
      if (rows.length === 0) {
        socket.write('HTTP/1.1 401 Unauthorized\r\n\r\n');
        socket.destroy();
        return;
      }
      const ownerId = rows[0].owner_id;
      wss.handleUpgrade(req, socket, head, (ws) => {
        if (!ownerSockets.has(ownerId)) ownerSockets.set(ownerId, new Set());
        ownerSockets.get(ownerId).add(ws);
        ws.on('close', () => {
          ownerSockets.get(ownerId)?.delete(ws);
        });
        ws.send(JSON.stringify({ type: 'ready' }));
      });
    } catch {
      socket.destroy();
    }
  });

  return {
    server,
    wss,
    async close() {
      for (const client of wss.clients) client.terminate();
      await new Promise((resolve) => wss.close(resolve));
      await new Promise((resolve) => server.close(resolve));
    },
  };
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const pool = createPoolFromEnv();
  const { server } = createKbiServer({ pool });
  const port = Number(process.env.PORT || 4000);
  const host = process.env.HOST || '0.0.0.0';
  server.listen(port, host, () => {
    console.log(`KBI MySQL API + web_menu listening on http://${host}:${port}`);
  });
}
