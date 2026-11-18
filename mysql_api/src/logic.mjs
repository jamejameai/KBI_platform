import crypto from 'node:crypto';

export class KbiError extends Error {
  constructor(code, status = 400) {
    super(`kbi:${code}`);
    this.code = code;
    this.status = status;
  }
}

export function sha256Buf(text) {
  return crypto.createHash('sha256').update(String(text), 'utf8').digest();
}

export function randomIdUrlSafe(bytes = 9) {
  return crypto.randomBytes(bytes).toString('base64url');
}

export function randomHex(bytes = 16) {
  return crypto.randomBytes(bytes).toString('hex');
}

export function isValidKey(key) {
  return typeof key === 'string' && /^[A-Za-z0-9_-]{16,64}$/.test(key);
}

export function isValidTableToken(token) {
  return typeof token === 'string' && /^[A-Za-z0-9_-]{22}$/.test(token);
}

export function isValidTableId(id) {
  return typeof id === 'string' && /^[A-Za-z0-9_-]{1,64}$/.test(id);
}

export function normalizePhone(raw) {
  const clean = String(raw || '').replace(/\s+/g, ' ').trim();
  if (!/^[0-9+ ]{0,20}$/.test(clean)) {
    throw new KbiError('invalidPhone');
  }
  return clean;
}

/**
 * Returns YYYY-MM-DD in Asia/Phnom_Penh (UTC+7, no DST).
 */
export function phnomPenhDate(date = new Date()) {
  const shifted = new Date(date.getTime() + 7 * 60 * 60 * 1000);
  return shifted.toISOString().slice(0, 10);
}

function isIntBetween(v, lo, hi) {
  return Number.isInteger(v) && v >= lo && v <= hi;
}

export function validateMenu(menu) {
  if (!menu || typeof menu !== 'object' || Array.isArray(menu)) {
    throw new KbiError('invalidMenu');
  }
  const { categories, items } = menu;
  if (!Array.isArray(categories) || !Array.isArray(items)) {
    throw new KbiError('invalidMenu');
  }
  if (categories.length > 200 || items.length > 1000) {
    throw new KbiError('invalidMenu');
  }
  if (Buffer.byteLength(JSON.stringify(menu), 'utf8') > 2_000_000) {
    throw new KbiError('invalidMenu');
  }

  const catIds = new Set();
  for (const c of categories) {
    if (!c || typeof c !== 'object' || typeof c.id !== 'string' || !c.name || typeof c.name !== 'object' || Array.isArray(c.name)) {
      throw new KbiError('invalidMenu');
    }
    if (catIds.has(c.id)) throw new KbiError('invalidMenu');
    catIds.add(c.id);
  }

  const itemIds = new Set();
  for (const item of items) {
    if (!item || typeof item !== 'object' || typeof item.id !== 'string' || itemIds.has(item.id)) {
      throw new KbiError('invalidMenu');
    }
    if (!catIds.has(item.categoryId) || !item.name || typeof item.name !== 'object' || Array.isArray(item.name)) {
      throw new KbiError('invalidMenu');
    }
    if (!isIntBetween(item.priceCents, 0, 100_000_000)) {
      throw new KbiError('invalidMenu');
    }
    if (item.imageUrl != null) {
      if (typeof item.imageUrl !== 'string' || item.imageUrl.length > 500) {
        throw new KbiError('invalidMenu');
      }
      if (
        item.imageUrl.length > 0 &&
        !/^(\/|https?:\/\/)/.test(item.imageUrl)
      ) {
        throw new KbiError('invalidMenu');
      }
    }
    const groups = item.groups ?? [];
    if (!Array.isArray(groups) || groups.length > 20) {
      throw new KbiError('invalidMenu');
    }
    itemIds.add(item.id);

    const groupIds = new Set();
    for (const g of groups) {
      if (!g || typeof g !== 'object' || typeof g.id !== 'string' || groupIds.has(g.id)) {
        throw new KbiError('invalidMenu');
      }
      if (!isIntBetween(g.minSelect, 0, 50) || !isIntBetween(g.maxSelect, 1, 50) || g.minSelect > g.maxSelect) {
        throw new KbiError('invalidMenu');
      }
      if (!Array.isArray(g.choices) || g.choices.length < 1 || g.choices.length > 50 || g.minSelect > g.choices.length) {
        throw new KbiError('invalidMenu');
      }
      groupIds.add(g.id);
      for (const ch of g.choices) {
        if (!ch || typeof ch !== 'object' || typeof ch.id !== 'string' || !isIntBetween(ch.priceDeltaCents ?? 0, 0, 100_000_000)) {
          throw new KbiError('invalidMenu');
        }
      }
    }
  }
}

export function validateTables(tables) {
  if (!Array.isArray(tables) || tables.length > 300) {
    throw new KbiError('invalidMenu');
  }
  for (const t of tables) {
    if (!t || typeof t !== 'object') throw new KbiError('invalidMenu');
    if (!isValidTableId(t.id)) throw new KbiError('invalidMenu');
    const name = typeof t.name === 'string' ? t.name : '';
    if (name.length < 1 || name.length > 60) throw new KbiError('invalidMenu');
    if (typeof t.active !== 'boolean') throw new KbiError('invalidMenu');
    if (!isValidTableToken(t.qrToken)) throw new KbiError('invalidMenu');
  }
}

export function priceLines(menu, rawLines) {
  if (!Array.isArray(rawLines) || rawLines.length === 0) {
    throw new KbiError('emptyOrder');
  }
  if (rawLines.length > 50) {
    throw new KbiError('tooManyLines');
  }

  const categories = new Map((menu.categories || []).map((c) => [c.id, c]));
  const items = new Map((menu.items || []).map((i) => [i.id, i]));
  const out = [];
  let total = 0;

  for (const line of rawLines) {
    if (!line || typeof line !== 'object' || typeof line.itemId !== 'string') {
      throw new KbiError('itemNotFound');
    }
    if (!isIntBetween(line.quantity, 1, 99)) {
      throw new KbiError('invalidQuantity');
    }
    if (line.note != null && typeof line.note !== 'string') {
      throw new KbiError('noteTooLong');
    }
    const note = (line.note || '').trim();
    if (note.length > 200) {
      throw new KbiError('noteTooLong');
    }

    const item = items.get(line.itemId);
    const cat = item ? categories.get(item.categoryId) : null;
    if (!item || !cat || item.published === false || cat.visible === false) {
      throw new KbiError('itemNotFound');
    }
    if (item.available === false) {
      throw new KbiError('itemUnavailable');
    }

    const choices = line.choices ?? {};
    if (!choices || typeof choices !== 'object' || Array.isArray(choices)) {
      throw new KbiError('optionInvalid');
    }
    const itemGroups = item.groups || [];
    const groupSet = new Set(itemGroups.map((g) => g.id));
    for (const gid of Object.keys(choices)) {
      if (!groupSet.has(gid)) throw new KbiError('optionInvalid');
    }

    let unit = item.priceCents;
    const selected = [];
    for (const g of itemGroups) {
      const ids = choices[g.id] ?? [];
      if (!Array.isArray(ids) || ids.some((x) => typeof x !== 'string')) {
        throw new KbiError('optionInvalid');
      }
      if (new Set(ids).size !== ids.length) {
        throw new KbiError('optionInvalid');
      }
      if (ids.length < g.minSelect) {
        throw new KbiError('optionMissing');
      }
      if (ids.length > g.maxSelect) {
        throw new KbiError('tooManyOptions');
      }
      const choiceMap = new Map(g.choices.map((c) => [c.id, c]));
      for (const cid of ids) {
        const ch = choiceMap.get(cid);
        if (!ch) throw new KbiError('optionInvalid');
        if (ch.available === false) throw new KbiError('optionUnavailable');
        const delta = ch.priceDeltaCents ?? 0;
        unit += delta;
        selected.push({
          groupId: g.id,
          choiceId: ch.id,
          groupName: g.name,
          choiceName: ch.name,
          priceDeltaCents: delta,
        });
      }
    }

    const snap = {
      itemId: item.id,
      name: item.name,
      basePriceCents: item.priceCents,
      quantity: line.quantity,
      options: selected,
      note,
    };
    if (item.productId != null) snap.productId = item.productId;
    out.push(snap);
    total += unit * line.quantity;
  }

  return { lines: out, total };
}

const TRANSITIONS = {
  newOrder: new Set(['accepted', 'rejected', 'cancelled']),
  accepted: new Set(['preparing', 'ready', 'cancelled']),
  preparing: new Set(['ready', 'cancelled']),
  ready: new Set(['served', 'completed', 'cancelled']),
  served: new Set(['completed']),
  completed: new Set(),
  rejected: new Set(),
  cancelled: new Set(),
};

export function canTransition(from, to, fulfillment = 'dineIn') {
  if (to === 'served' && fulfillment !== 'dineIn') return false;
  return TRANSITIONS[from]?.has(to) ?? false;
}

export function buildPublicMenuPayload({ shop, menu, table, hasToken }) {
  const cats = (menu.categories || [])
    .filter((c) => c.visible !== false)
    .map((c) => ({ id: c.id, name: c.name }));
  const catSet = new Set(cats.map((c) => c.id));
  const items = (menu.items || [])
    .filter((i) => i.published !== false && catSet.has(i.categoryId))
    .map((i) => ({
      id: i.id,
      categoryId: i.categoryId,
      name: i.name,
      description: i.description || {},
      ...(typeof i.imageUrl === 'string' && i.imageUrl.length > 0
        ? { imageUrl: i.imageUrl }
        : {}),
      priceCents: i.priceCents,
      available: i.available !== false,
      groups: i.groups || [],
    }));
  return {
    shop: {
      publicId: shop.public_id,
      name: shop.name,
      orderingOpen: Boolean(shop.ordering_open),
      khrPerUsd: shop.khr_per_usd,
    },
    table: table ? { name: table.name, active: Boolean(table.active) } : null,
    tableTokenValid: !hasToken || Boolean(table),
    categories: cats,
    items,
  };
}

export function orderToJson(row, events) {
  const parseJson = (v) => (typeof v === 'string' ? JSON.parse(v) : v);
  return {
    id: row.id,
    number: row.number,
    source: row.source,
    fulfillment: row.fulfillment,
    lines: parseJson(row.lines),
    createdAt: new Date(row.created_at).toISOString(),
    updatedAt: new Date(row.updated_at).toISOString(),
    idempotencyKey: row.idempotency_key,
    tableId: row.table_id,
    tableName: row.table_name,
    note: row.note,
    customerName: row.customer_name,
    customerPhone: row.customer_phone,
    status: row.status,
    paymentStatus: row.payment_status,
    paymentMethod: row.payment_method,
    history: (events || []).map((e) => ({
      status: e.status,
      at: new Date(e.at).toISOString(),
    })),
  };
}
