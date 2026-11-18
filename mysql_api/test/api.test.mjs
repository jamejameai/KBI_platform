import assert from 'node:assert/strict';
import http from 'node:http';
import test from 'node:test';
import { WebSocket } from 'ws';

import { canTransition, priceLines, validateMenu } from '../src/logic.mjs';
import { createKbiServer, createPoolFromEnv } from '../src/server.mjs';

test('unit: priceLines computes server prices and ignores client tampering', () => {
  const menu = {
    categories: [{ id: 'c1', name: { km: 'កាហ្វេ', en: 'Coffee' }, visible: true }],
    items: [
      {
        id: 'latte',
        categoryId: 'c1',
        name: { km: 'ឡាតេ', en: 'Latte' },
        priceCents: 225,
        available: true,
        published: true,
        groups: [
          {
            id: 'size',
            name: { en: 'Size' },
            minSelect: 1,
            maxSelect: 1,
            choices: [
              { id: 's', name: { en: 'Small' }, priceDeltaCents: 0 },
              { id: 'l', name: { en: 'Large' }, priceDeltaCents: 50 },
            ],
          },
        ],
      },
    ],
  };
  validateMenu(menu);
  const res = priceLines(menu, [
    { itemId: 'latte', quantity: 2, choices: { size: ['l'] }, priceCents: 1, totalCents: 1 },
  ]);
  assert.equal(res.total, 550);
  assert.equal(res.lines[0].basePriceCents, 225);
  assert.equal(canTransition('ready', 'served', 'dineIn'), true);
  assert.equal(canTransition('ready', 'served', 'takeaway'), false);
});

test('integration against real MySQL: auth, publish, QR order, WS poke, status & tracking', async () => {
  const pool = createPoolFromEnv();
  const otps = new Map();
  const { server, close } = createKbiServer({
    pool,
    onOtpGenerated: (email, code) => otps.set(email, code),
  });

  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address();
  const base = `http://127.0.0.1:${port}`;
  const testEmail = `kbi-mysql-test-${Date.now()}@example.com`;

  async function req(p, { method = 'GET', token, body } = {}) {
    const headers = {};
    if (body !== undefined) headers['Content-Type'] = 'application/json';
    if (token) headers.Authorization = `Bearer ${token}`;
    const res = await fetch(`${base}${p}`, {
      method,
      headers,
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    const json = await res.json().catch(() => null);
    return { status: res.status, json };
  }

  let ws;
  let webhookServer;
  try {
    // Health & web_menu static + config.js
    const health = await req('/health');
    assert.equal(health.status, 200);
    assert.equal(health.json.db, 'mysql');

    const cfgRes = await fetch(`${base}/config.js`);
    assert.equal(cfgRes.status, 200);
    assert.match(await cfgRes.text(), /window\.KBI_CONFIG/);

    const sampleRes = await fetch(`${base}/samples/menu_latte.jpg`);
    assert.equal(sampleRes.status, 200);
    assert.equal(sampleRes.headers.get('content-type'), 'image/jpeg');
    assert.ok((await sampleRes.arrayBuffer()).byteLength > 1000);

    // OTP sign-in
    const send = await req('/api/auth/send-code', {
      method: 'POST',
      body: { email: testEmail },
    });
    assert.equal(send.status, 200);
    const code = otps.get(testEmail);
    assert.match(code, /^\d{6}$/);

    const badVerify = await req('/api/auth/verify-code', {
      method: 'POST',
      body: { email: testEmail, code: '000000' === code ? '000001' : '000000' },
    });
    assert.equal(badVerify.status, 401);

    const verify = await req('/api/auth/verify-code', {
      method: 'POST',
      body: { email: testEmail, code },
    });
    assert.equal(verify.status, 200);
    const { token } = verify.json;
    assert.ok(token.length > 20);

    // Connect WebSocket listener
    ws = new WebSocket(`ws://127.0.0.1:${port}/api/owner/ws?token=${encodeURIComponent(token)}`);
    const wsEvents = [];
    await new Promise((resolve, reject) => {
      ws.on('message', (d) => {
        const parsed = JSON.parse(String(d));
        wsEvents.push(parsed);
        if (parsed.type === 'ready') resolve();
      });
      ws.on('error', reject);
    });

    // Ensure shop + publish menu & table
    const shop1 = await req('/api/owner/shop', {
      method: 'POST',
      token,
      body: { name: 'MySQL Test Café' },
    });
    const shop2 = await req('/api/owner/shop', {
      method: 'POST',
      token,
      body: { name: 'Ignored' },
    });
    assert.equal(shop1.json.publicId, shop2.json.publicId);
    const publicId = shop1.json.publicId;

    // Webhook server for receiving dispatched order JSON & test ping
    const webhookCalls = [];
    webhookServer = http.createServer(async (wReq, wRes) => {
      const chunks = [];
      for await (const c of wReq) chunks.push(c);
      const data = JSON.parse(Buffer.concat(chunks).toString('utf8') || '{}');
      webhookCalls.push({
        method: wReq.method,
        headers: wReq.headers,
        body: data,
      });
      wRes.writeHead(200, { 'Content-Type': 'application/json' });
      wRes.end(JSON.stringify({ received: true }));
    });
    await new Promise((r) => webhookServer.listen(0, '127.0.0.1', r));
    const webhookPort = webhookServer.address().port;
    const webhookUrl = `http://127.0.0.1:${webhookPort}/kbi-webhook`;

    // Configure shop webhook URL
    const updateWh = await req('/api/owner/shop', {
      method: 'PATCH',
      token,
      body: { webhookUrl },
    });
    assert.equal(updateWh.status, 200);
    assert.equal(updateWh.json.webhookUrl, webhookUrl);

    // Test PATCH /api/owner/shop validations
    const badName = await req('/api/owner/shop', {
      method: 'PATCH',
      token,
      body: { name: 'A'.repeat(121) },
    });
    assert.equal(badName.status, 400);

    const badOpen = await req('/api/owner/shop', {
      method: 'PATCH',
      token,
      body: { orderingOpen: 'yes' },
    });
    assert.equal(badOpen.status, 400);

    const badRate = await req('/api/owner/shop', {
      method: 'PATCH',
      token,
      body: { khrPerUsd: 500 },
    });
    assert.equal(badRate.status, 400);

    // Test readJsonBody non-object rejection
    const resArray = await fetch(`${base}/api/owner/shop`, {
      method: 'PATCH',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify([1, 2, 3]),
    });
    assert.equal(resArray.status, 400);

    // Test webhook ping endpoint
    const testWh = await req('/api/owner/webhook/test', {
      method: 'POST',
      token,
      body: { url: webhookUrl },
    });
    assert.equal(testWh.status, 200);
    assert.equal(testWh.json.ok, true);
    assert.equal(testWh.json.status, 200);
    assert.equal(webhookCalls.length, 1);
    assert.equal(webhookCalls[0].body.event, 'webhook.test');
    assert.equal(webhookCalls[0].body.shop.publicId, publicId);

    // Upload image & attach to menu item
    const sampleImg = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46, 0x49, 0x46]);
    const badMime = await req('/api/owner/images', {
      method: 'POST',
      token,
      body: { mime: 'image/svg+xml', dataBase64: sampleImg.toString('base64') },
    });
    assert.equal(badMime.status, 400);

    const imgUp = await req('/api/owner/images', {
      method: 'POST',
      token,
      body: { mime: 'image/jpeg', dataBase64: sampleImg.toString('base64') },
    });
    assert.equal(imgUp.status, 200);
    assert.match(imgUp.json.imageUrl, /^\/api\/images\/[0-9a-f]{64}$/);

    const imgGet = await fetch(`${base}${imgUp.json.imageUrl}`);
    assert.equal(imgGet.status, 200);
    assert.equal(imgGet.headers.get('content-type'), 'image/jpeg');
    assert.equal(imgGet.headers.get('x-content-type-options'), 'nosniff');
    assert.deepEqual(Buffer.from(await imgGet.arrayBuffer()), sampleImg);

    const qrToken = 'MysqlTable1MysqlTable1'; // 22 chars
    const pub = await req('/api/owner/publish', {
      method: 'POST',
      token,
      body: {
        menu: {
          categories: [{ id: 'c1', name: { km: 'កាហ្វេ', en: 'Coffee' }, visible: true }],
          items: [
            {
              id: 'i1',
              categoryId: 'c1',
              name: { km: 'កាហ្វេទឹកកក', en: 'Iced Coffee' },
              imageUrl: imgUp.json.imageUrl,
              priceCents: 150,
              available: true,
              published: true,
              groups: [],
            },
          ],
        },
        tables: [{ id: 't1', name: '1', active: true, qrToken }],
      },
    });
    assert.equal(pub.status, 200);
    assert.equal(pub.json.version, 1);

    // Public menu check
    const pubMenu = await req('/rest/v1/rpc/get_public_menu', {
      method: 'POST',
      body: { p_public_id: publicId, p_table_token: qrToken },
    });
    assert.equal(pubMenu.status, 200);
    assert.equal(pubMenu.json.tableTokenValid, true);
    assert.equal(pubMenu.json.table.name, '1');
    assert.equal(pubMenu.json.items[0].imageUrl, imgUp.json.imageUrl);

    // Forged QR token rejected
    const forged = await req('/rest/v1/rpc/place_order', {
      method: 'POST',
      body: {
        p_public_id: publicId,
        p_idempotency_key: 'mysql-forged-key-0001',
        p_lines: [{ itemId: 'i1', quantity: 1 }],
        p_table_token: 'ForgedTokenForgedToken',
      },
    });
    assert.equal(forged.status, 400);
    assert.equal(forged.json.message, 'kbi:tableInvalid');

    // Valid QR order (server prices ignoring tampered priceCents)
    const idemKey = `mysql-qr-${Date.now()}-0001`;
    const placed = await req('/rest/v1/rpc/place_order', {
      method: 'POST',
      body: {
        p_public_id: publicId,
        p_idempotency_key: idemKey,
        p_lines: [{ itemId: 'i1', quantity: 3, priceCents: 1 }],
        p_table_token: qrToken,
      },
    });
    assert.equal(placed.status, 200);
    assert.equal(placed.json.totalCents, 450);
    assert.equal(placed.json.duplicate, false);

    // Duplicate retry returns same order
    const dup = await req('/rest/v1/rpc/place_order', {
      method: 'POST',
      body: {
        p_public_id: publicId,
        p_idempotency_key: idemKey,
        p_lines: [{ itemId: 'i1', quantity: 3 }],
        p_table_token: qrToken,
      },
    });
    assert.equal(dup.status, 200);
    assert.equal(dup.json.duplicate, true);
    assert.equal(dup.json.trackingToken, placed.json.trackingToken);

    // WS received order_changed with order summary
    await new Promise((r) => setTimeout(r, 60));
    assert.ok(wsEvents.some((e) => e.type === 'order_changed'));

    // Webhook receiver caught order.created with full order JSON
    const orderCreatedWebhook = webhookCalls.find((c) => c.body.event === 'order.created');
    assert.ok(orderCreatedWebhook, 'Webhook should receive order.created event');
    assert.equal(orderCreatedWebhook.body.order.number, 1);
    assert.equal(orderCreatedWebhook.body.order.tableName, '1');
    assert.equal(orderCreatedWebhook.body.order.totalCents, 450);
    assert.equal(orderCreatedWebhook.headers['x-kbi-event'], 'order.created');

    // Owner fetches orders and completes lifecycle
    const ordersRes = await req('/api/owner/orders', { token });
    assert.equal(ordersRes.status, 200);
    assert.equal(ordersRes.json.length, 1);
    const orderId = ordersRes.json[0].id;

    const badTrans = await req(`/api/owner/orders/${orderId}/status`, {
      method: 'POST',
      token,
      body: { status: 'completed', paymentMethod: 'cash' },
    });
    assert.equal(badTrans.status, 400);
    assert.equal(badTrans.json.code, 'invalidTransition');

    for (const st of ['accepted', 'preparing', 'ready', 'served']) {
      const r = await req(`/api/owner/orders/${orderId}/status`, {
        method: 'POST',
        token,
        body: { status: st },
      });
      assert.equal(r.status, 200);
      assert.equal(r.json.status, st);
    }

    const done = await req(`/api/owner/orders/${orderId}/status`, {
      method: 'POST',
      token,
      body: { status: 'completed', paymentMethod: 'khqrCheckedByStaff' },
    });
    assert.equal(done.status, 200);
    assert.equal(done.json.paymentStatus, 'paid');
    assert.equal(done.json.paymentMethod, 'khqrCheckedByStaff');

    // Customer tracking reflects completed
    const track = await req('/rest/v1/rpc/get_order_status', {
      method: 'POST',
      body: { p_tracking_token: placed.json.trackingToken },
    });
    assert.equal(track.status, 200);
    assert.equal(track.json.status, 'completed');

    // Staff order
    const staff = await req('/api/owner/orders', {
      method: 'POST',
      token,
      body: {
        idempotencyKey: `mysql-staff-${Date.now()}-001`,
        lines: [{ itemId: 'i1', quantity: 2 }],
        fulfillment: 'takeaway',
        customerName: 'Dara',
      },
    });
    assert.equal(staff.status, 200);
    assert.equal(staff.json.status, 'accepted');
    assert.equal(staff.json.number, 2);

    // Rate limit test: 4 more QR orders succeed (total 5), 6th is rateLimited
    for (let i = 2; i <= 5; i++) {
      const r = await req('/rest/v1/rpc/place_order', {
        method: 'POST',
        body: {
          p_public_id: publicId,
          p_idempotency_key: `mysql-rate-${Date.now()}-${i}`,
          p_lines: [{ itemId: 'i1', quantity: 1 }],
          p_table_token: qrToken,
        },
      });
      assert.equal(r.status, 200);
    }
    const sixth = await req('/rest/v1/rpc/place_order', {
      method: 'POST',
      body: {
        p_public_id: publicId,
        p_idempotency_key: `mysql-rate-${Date.now()}-6`,
        p_lines: [{ itemId: 'i1', quantity: 1 }],
        p_table_token: qrToken,
      },
    });
    assert.equal(sixth.status, 400);
    assert.equal(sixth.json.message, 'kbi:rateLimited');

    // Sign out invalidates token
    const signOut = await req('/api/auth/sign-out', { method: 'POST', token });
    assert.equal(signOut.status, 200);
    const afterSignOut = await req('/api/owner/orders', { token });
    assert.equal(afterSignOut.status, 401);
  } finally {
    if (ws && ws.readyState === 1) ws.close();
    if (webhookServer) await new Promise((r) => webhookServer.close(r));
    await pool.query('DELETE FROM auth_codes WHERE email = ?', [testEmail]);
    await pool.query('DELETE FROM owners WHERE email = ?', [testEmail]);
    await close();
    await pool.end();
  }
});
