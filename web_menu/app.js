// KBI customer menu: browse, order and track — no app install, no account.
//
// Security notes
// * All text from the server is inserted with textContent (never innerHTML).
// * The page never sends prices; the server prices every order itself.
// * One idempotency key per checkout, kept until it succeeds, so retries and
//   double taps can never create two orders.

const CFG = window.KBI_CONFIG || {};
const app = document.getElementById('app');
const sheetRoot = document.getElementById('sheet-root');
const toastEl = document.getElementById('toast');

// ------------------------------------------------------------------ text

const T = {
  km: {
    loading: 'កំពុងផ្ទុក…',
    table: (n) => `តុ ${n}`,
    pickup: 'កុម្ម៉ង់មកយក',
    search: 'ស្វែងរកម្ហូប ឬភេសជ្ជៈ',
    all: 'ទាំងអស់',
    soldOut: 'អស់',
    nothing: 'រកមិនឃើញ',
    emptyMenu: 'ម៉ឺនុយមិនទាន់មានមុខម្ហូបទេ',
    required: 'ចាំបាច់',
    optional: 'មិនចាំបាច់',
    pickOne: 'ជ្រើសមួយ',
    pickUpTo: (n) => `ជ្រើសរហូតដល់ ${n}`,
    chooseRequired: 'សូមជ្រើសជម្រើសដែលចាំបាច់',
    addPrice: (p) => `បន្ថែម · ${p}`,
    instructions: 'សំណូមពរពិសេស',
    instructionsHint: 'ឧ. មិនដាក់ម្ទេស',
    viewOrder: 'មើលការកុម្ម៉ង់',
    inOrder: (n) => `មាន ${n} ក្នុងការកុម្ម៉ង់`,
    addNote: 'បន្ថែមកំណត់សម្គាល់',
    addMore: 'បន្ថែមមុខម្ហូបទៀត',
    receipt: 'វិក្កយបត្រ',
    thanks: 'សូមអរគុណ! សូមបង់ប្រាក់នៅហាង។',
    placeOrderTotal: (p) => `ដាក់ការកុម្ម៉ង់ · ${p}`,
    yourOrder: 'ការកុម្ម៉ង់របស់អ្នក',
    total: 'សរុប',
    name: 'ឈ្មោះរបស់អ្នក',
    phone: 'លេខទូរសព្ទ',
    note: 'កំណត់សម្គាល់',
    placeOrder: 'ដាក់ការកុម្ម៉ង់',
    placing: 'កំពុងផ្ញើ…',
    priceNote: 'បង់ប្រាក់នៅហាង។ ហាងនឹងបញ្ជាក់ការកុម្ម៉ង់។',
    remove: 'ដកចេញ',
    close: 'បិទ',
    less: 'បន្ថយ',
    more: 'បន្ថែម',
    closed: 'ហាងមិនទទួលការកុម្ម៉ង់ពេលនេះទេ',
    closedBody: 'អ្នកនៅតែអាចមើលម៉ឺនុយបាន។',
    badTable: 'កូដ QR នេះលែងប្រើបានហើយ',
    badTableBody: 'សូមសួរបុគ្គលិកដើម្បីកុម្ម៉ង់។',
    shopMissing: 'រកមិនឃើញហាងនេះទេ',
    menuMissing: 'ហាងមិនទាន់បោះពុម្ពម៉ឺនុយទេ',
    notConfigured: 'ម៉ឺនុយនេះមិនទាន់បានកំណត់',
    network: 'មិនអាចភ្ជាប់បានទេ។ សូមពិនិត្យអ៊ីនធឺណិត ហើយព្យាយាមម្តងទៀត។',
    retry: 'ព្យាយាមម្តងទៀត',
    order: 'ការកុម្ម៉ង់',
    orderMore: 'កុម្ម៉ង់បន្ថែម',
    trackHint: 'ទំព័រនេះធ្វើបច្ចុប្បន្នភាពដោយស្វ័យប្រវត្តិ។',
    yourLastOrder: (n) => `ការកុម្ម៉ង់របស់អ្នក #${n}`,
    viewStatus: 'មើលស្ថានភាព',
    trackMissing: 'រកមិនឃើញការកុម្ម៉ង់នេះទេ',
    status: {
      newOrder: 'បានផ្ញើ — រង់ចាំហាងទទួល',
      accepted: 'ហាងបានទទួល',
      preparing: 'កំពុងរៀបចំ',
      ready: 'រួចរាល់',
      served: 'បានបម្រើ',
      completed: 'បានបញ្ចប់',
      rejected: 'ហាងមិនអាចទទួលការកុម្ម៉ង់នេះបានទេ',
      cancelled: 'ការកុម្ម៉ង់ត្រូវបានបោះបង់',
    },
    step: {
      newOrder: 'បានផ្ញើ', accepted: 'បានទទួល', preparing: 'កំពុងរៀបចំ',
      ready: 'រួចរាល់', served: 'បានបម្រើ', completed: 'បានមកយក',
    },
    errors: {
      orderingClosed: 'ហាងមិនទទួលការកុម្ម៉ង់ពេលនេះទេ',
      itemUnavailable: 'មុខម្ហូបមួយទើបតែអស់។ សូមពិនិត្យការកុម្ម៉ង់។',
      itemNotFound: 'មុខម្ហូបមួយលែងមានលើម៉ឺនុយ។',
      optionUnavailable: 'ជម្រើសមួយទើបតែអស់។',
      optionMissing: 'សូមជ្រើសជម្រើសដែលចាំបាច់។',
      optionInvalid: 'ជម្រើសមិនត្រឹមត្រូវ។ សូមព្យាយាមម្តងទៀត។',
      tooManyOptions: 'ជម្រើសច្រើនពេក។',
      tableInvalid: 'កូដ QR នេះលែងប្រើបានហើយ។ សូមសួរបុគ្គលិក។',
      tableInactive: 'តុនេះមិនទទួលការកុម្ម៉ង់ទេ។ សូមសួរបុគ្គលិក។',
      rateLimited: 'ការកុម្ម៉ង់ច្រើនពេក។ សូមរង់ចាំបន្តិច។',
      nameRequired: 'សូមបញ្ចូលឈ្មោះរបស់អ្នក។',
      invalidPhone: 'លេខទូរសព្ទមិនត្រឹមត្រូវ។',
      noteTooLong: 'កំណត់សម្គាល់វែងពេក។',
      invalidQuantity: 'ចំនួនមិនត្រឹមត្រូវ។',
      emptyOrder: 'សូមបន្ថែមមុខម្ហូប។',
    },
  },
  en: {
    loading: 'Loading…',
    table: (n) => `Table ${n}`,
    pickup: 'Order for pickup',
    search: 'Search food or drinks',
    all: 'All',
    soldOut: 'Sold out',
    nothing: 'Nothing found',
    emptyMenu: 'The menu has no items yet',
    required: 'Required',
    optional: 'Optional',
    pickOne: 'Pick one',
    pickUpTo: (n) => `Pick up to ${n}`,
    chooseRequired: 'Choose the required options',
    addPrice: (p) => `Add · ${p}`,
    instructions: 'Special instructions',
    instructionsHint: 'e.g. No chilli',
    viewOrder: 'View order',
    inOrder: (n) => `${n} in your order`,
    addNote: 'Add a note',
    addMore: 'Add more items',
    receipt: 'Receipt',
    thanks: 'Thank you! Please pay at the shop.',
    placeOrderTotal: (p) => `Place order · ${p}`,
    yourOrder: 'Your order',
    total: 'Total',
    name: 'Your name',
    phone: 'Phone',
    note: 'Note',
    placeOrder: 'Place order',
    placing: 'Sending…',
    priceNote: 'Pay at the shop. The shop confirms your order.',
    remove: 'Remove',
    close: 'Close',
    less: 'Fewer',
    more: 'More',
    closed: 'The shop is not taking orders right now',
    closedBody: 'You can still look at the menu.',
    badTable: 'This QR code is no longer valid',
    badTableBody: 'Please ask a staff member to order.',
    shopMissing: 'Shop not found',
    menuMissing: 'This shop has not published its menu yet',
    notConfigured: 'This menu is not set up yet',
    network: 'Could not connect. Check your internet and try again.',
    retry: 'Try again',
    order: 'Order',
    orderMore: 'Order more',
    trackHint: 'This page updates by itself.',
    yourLastOrder: (n) => `Your order #${n}`,
    viewStatus: 'View status',
    trackMissing: 'Order not found',
    status: {
      newOrder: 'Sent — waiting for the shop',
      accepted: 'Accepted by the shop',
      preparing: 'Being prepared',
      ready: 'Ready',
      served: 'Served',
      completed: 'Completed',
      rejected: 'The shop could not accept this order',
      cancelled: 'This order was cancelled',
    },
    step: {
      newOrder: 'Sent', accepted: 'Accepted', preparing: 'Preparing',
      ready: 'Ready', served: 'Served', completed: 'Picked up',
    },
    errors: {
      orderingClosed: 'The shop is not taking orders right now.',
      itemUnavailable: 'An item just sold out. Please check your order.',
      itemNotFound: 'An item is no longer on the menu.',
      optionUnavailable: 'An option just ran out.',
      optionMissing: 'Please choose the required options.',
      optionInvalid: 'Some options are not valid. Please try again.',
      tooManyOptions: 'Too many options chosen.',
      tableInvalid: 'This QR code is no longer valid. Please ask staff.',
      tableInactive: 'This table is not taking orders. Please ask staff.',
      rateLimited: 'Too many orders. Please wait a moment.',
      nameRequired: 'Please enter your name.',
      invalidPhone: 'Phone number is not valid.',
      noteTooLong: 'Note is too long.',
      invalidQuantity: 'Quantity is not valid.',
      emptyOrder: 'Add at least one item.',
    },
  },
};

const store = {
  get(k) { try { return localStorage.getItem(k); } catch { return null; } },
  set(k, v) { try { localStorage.setItem(k, v); } catch { /* private mode */ } },
  sget(k) { try { return sessionStorage.getItem(k); } catch { return null; } },
  sset(k, v) { try { sessionStorage.setItem(k, v); } catch { /* ignore */ } },
  sdel(k) { try { sessionStorage.removeItem(k); } catch { /* ignore */ } },
};

let lang = store.get('kbi_lang') ||
  ((navigator.languages || [navigator.language || '']).some((l) => String(l).startsWith('en')) &&
   !(navigator.languages || []).some((l) => String(l).startsWith('km')) ? 'en' : 'km');
const t = () => T[lang];
const txt = (lt) => {
  if (!lt || typeof lt !== 'object') return '';
  const a = lang === 'km' ? lt.km : lt.en;
  return (a && a.trim()) ? a : ((lang === 'km' ? lt.en : lt.km) || '');
};

// ----------------------------------------------------------------- money

function group(n) { return String(n).replace(/\B(?=(\d{3})+(?!\d))/g, ','); }
function usd(c) { return `$${group(Math.floor(c / 100))}.${String(c % 100).padStart(2, '0')}`; }
function khr(c, rate) { return `${group(Math.floor((c * rate + 5000) / 10000) * 100)}៛`; }

// ------------------------------------------------------------------- dom

function h(tag, props, ...children) {
  const el = document.createElement(tag);
  for (const [k, v] of Object.entries(props || {})) {
    if (v == null || v === false) continue;
    if (k === 'class') el.className = v;
    else if (k === 'text') el.textContent = v;
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v);
    else if (k === 'value') el.value = v;
    // Via CSSOM, which the Content-Security-Policy allows (inline style
    // attributes are blocked).
    else if (k === 'style') el.style.cssText = v;
    else el.setAttribute(k, v === true ? '' : v);
  }
  for (const c of children.flat(Infinity)) {
    if (c == null || c === false) continue;
    el.append(c instanceof Node ? c : document.createTextNode(String(c)));
  }
  return el;
}

/** Replaces an element's children, flattening nested arrays and skipping
 * null/false (replaceChildren would print them as text). */
function fill(el, ...children) {
  el.replaceChildren(...children.flat(Infinity).filter((c) => c != null && c !== false && c !== ''));
}

function toast(msg) {
  toastEl.textContent = msg;
  toastEl.hidden = false;
  clearTimeout(toast.timer);
  toast.timer = setTimeout(() => { toastEl.hidden = true; }, 3500);
}

// ------------------------------------------------------------------- api

class ApiError extends Error {
  constructor(code) { super(code); this.code = code; }
}

async function rpc(fn, args) {
  if (!CFG.supabaseUrl || !CFG.anonKey) throw new ApiError('notConfigured');
  const headers = { apikey: CFG.anonKey, 'Content-Type': 'application/json' };
  if (CFG.anonKey.startsWith('eyJ')) headers.Authorization = `Bearer ${CFG.anonKey}`;
  let res;
  try {
    res = await fetch(`${CFG.supabaseUrl.replace(/\/+$/, '')}/rest/v1/rpc/${fn}`, {
      method: 'POST', headers, body: JSON.stringify(args),
    });
  } catch {
    throw new ApiError('network');
  }
  const body = await res.json().catch(() => null);
  if (!res.ok) {
    const m = (body && body.message) || '';
    throw new ApiError(m.startsWith('kbi:') ? m.slice(4) : (res.status >= 500 ? 'network' : 'unknown'));
  }
  return body;
}

function errorText(code) {
  return t().errors[code] || (code === 'network' ? t().network : t().network);
}

function newKey() {
  const b = new Uint8Array(16);
  crypto.getRandomValues(b);
  return btoa(String.fromCharCode(...b)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

// ----------------------------------------------------------------- state

const route = parseRoute();
const state = {
  menu: null,
  cart: [], // {itemId, choices: {gid: [cid]}, note, quantity}
  category: null,
  query: '',
};

function parseRoute() {
  const p = location.pathname.split('/').filter(Boolean);
  const q = new URLSearchParams(location.search);
  if (p[0] === 'o' && p[1]) return { view: 'track', tracking: p[1] };
  if (p[0] === 'm' && p[1]) return { view: 'menu', shop: p[1], token: q.get('t') || '' };
  return { view: 'none' };
}

const cartKey = () => `kbi_cart_${route.shop}_${route.token}`;
const checkoutKey = () => `kbi_checkout_${route.shop}_${route.token}`;

function saveCart() { store.sset(cartKey(), JSON.stringify(state.cart)); }
function loadCart() {
  try { state.cart = JSON.parse(store.sget(cartKey()) || '[]'); } catch { state.cart = []; }
  if (!Array.isArray(state.cart)) state.cart = [];
}

function recentOrders() {
  try { return JSON.parse(store.get('kbi_orders') || '[]'); } catch { return []; }
}
function rememberOrder(o) {
  const list = [o, ...recentOrders().filter((x) => x.tracking !== o.tracking)].slice(0, 10);
  store.set('kbi_orders', JSON.stringify(list));
}

// -------------------------------------------------------------- pricing
// Display only. The server recalculates everything when the order is placed.

const itemById = (id) => state.menu.items.find((i) => i.id === id);

function unitPrice(item, choices) {
  let c = item.priceCents;
  for (const g of item.groups || []) {
    for (const id of choices[g.id] || []) {
      const ch = g.choices.find((x) => x.id === id);
      if (ch) c += ch.priceDeltaCents;
    }
  }
  return c;
}
function lineTotal(l) {
  const item = itemById(l.itemId);
  return item ? unitPrice(item, l.choices) * l.quantity : 0;
}
const cartCount = () => state.cart.reduce((a, l) => a + l.quantity, 0);
const cartTotal = () => state.cart.reduce((a, l) => a + lineTotal(l), 0);

// ---------------------------------------------------------------- views

function setLang(l) {
  lang = l;
  store.set('kbi_lang', l);
  document.documentElement.lang = l;
  render();
}

function langButton() {
  return h('button', {
    class: 'pill', type: 'button', lang: lang === 'km' ? 'en' : 'km',
    onclick: () => setLang(lang === 'km' ? 'en' : 'km'),
  }, lang === 'km' ? 'English' : 'ខ្មែរ');
}

function renderLoading() {
  fill(app, h('div', { class: 'loading' },
    h('div', { class: 'spinner', role: 'progressbar', 'aria-label': t().loading })));
}

function renderProblem(title, body, retry) {
  fill(app, h('div', { class: 'page' },
    h('div', { class: 'header' }, h('h1', { text: title }), langButton()),
    body ? h('p', { class: 'sub', text: body }) : null,
    retry ? h('button', { class: 'secondary-btn', type: 'button', onclick: retry, text: t().retry }) : null));
}

function render() {
  document.documentElement.lang = lang;
  if (route.view === 'menu') return state.menu ? renderMenu() : loadMenu();
  if (route.view === 'track') return renderTrack();
  return renderProblem(t().shopMissing);
}

async function loadMenu() {
  renderLoading();
  try {
    state.menu = await rpc('get_public_menu', { p_public_id: route.shop, p_table_token: route.token || null });
    loadCart();
    // Drop cart lines whose items vanished from the menu.
    state.cart = state.cart.filter((l) => itemById(l.itemId));
    document.title = state.menu.shop.name || 'Menu';
    renderMenu();
  } catch (e) {
    if (e.code === 'shopNotFound') renderProblem(t().shopMissing);
    else if (e.code === 'menuNotPublished') renderProblem(t().menuMissing);
    else if (e.code === 'notConfigured') renderProblem(t().notConfigured);
    else renderProblem(t().network, null, loadMenu);
  }
}

function canOrder() {
  const m = state.menu;
  return m.shop.orderingOpen && m.tableTokenValid && !(m.table && !m.table.active);
}

// ----------------------------------------------------------------- icons
// Simple line icons (inline SVG, no icon font, nothing from outside).

const ICONS = {
  plus: 'M12 5v14M5 12h14',
  search: 'M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14Zm9 16-4.35-4.35',
  table: 'M3 7h18M6 7v12M18 7v12M6 12h12',
  bag: 'M6 8h12l-1 12H7L6 8Zm3 0V7a3 3 0 0 1 6 0v1',
  check: 'M5 12.5l4.5 4.5L19 7.5',
  clock: 'M12 7v5l3 2M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18Z',
  close: 'M6 6l12 12M18 6 6 18',
  note: 'M5 4h10l4 4v12H5V4Zm10 0v4h4M8 12h8M8 16h5',
  xcircle: 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18ZM9 9l6 6M15 9l-6 6',
  chevron: 'M9 6l6 6-6 6',
};

function icon(name, size = 20, stroke = 1.8) {
  const ns = 'http://www.w3.org/2000/svg';
  const svg = document.createElementNS(ns, 'svg');
  for (const [k, v] of Object.entries({
    viewBox: '0 0 24 24', width: size, height: size, fill: 'none', stroke: 'currentColor',
    'stroke-width': stroke, 'stroke-linecap': 'round', 'stroke-linejoin': 'round', 'aria-hidden': 'true',
  })) svg.setAttribute(k, String(v));
  const p = document.createElementNS(ns, 'path');
  p.setAttribute('d', ICONS[name]);
  svg.append(p);
  return svg;
}

// ------------------------------------------------------------------ menu

function whereLine(table, pickup) {
  if (table) return h('p', { class: 'where' }, icon('table', 15), t().table(table));
  return pickup ? h('p', { class: 'where' }, icon('bag', 15), t().pickup) : null;
}

function renderMenu() {
  const m = state.menu;
  const q = state.query.trim().toLowerCase();
  const matches = (i) => !q ||
    [i.name.km, i.name.en, i.description?.km, i.description?.en]
      .some((s) => (s || '').toLowerCase().includes(q));

  const notices = [];
  if (!m.tableTokenValid || (m.table && !m.table.active)) {
    notices.push(h('div', { class: 'notice problem' },
      h('strong', { text: t().badTable }), t().badTableBody));
  } else if (!m.shop.orderingOpen) {
    notices.push(h('div', { class: 'notice problem' },
      h('strong', { text: t().closed }), t().closedBody));
  }
  const last = recentOrders().find((o) => o.shop === route.shop &&
    Date.now() - o.at < 6 * 3600 * 1000);
  if (last) {
    notices.push(h('a', { class: 'notice link', href: `/o/${encodeURIComponent(last.tracking)}` },
      h('span', { class: 'notice-icon' }, icon('clock', 18)),
      h('span', { class: 'grow', text: t().yourLastOrder(last.number) }),
      h('span', { class: 'muted', text: t().viewStatus }), icon('chevron', 16)));
  }

  const sections = [];
  for (const c of m.categories) {
    if (state.category && state.category !== c.id) continue;
    const items = m.items.filter((i) => i.categoryId === c.id && matches(i));
    if (!items.length) continue;
    sections.push(h('section', { class: 'cat-section' },
      h('h2', { class: 'section-title', text: txt(c.name) }),
      h('div', { class: 'grid' }, items.map(itemCard))));
  }

  const search = h('label', { class: 'search' }, icon('search', 18),
    h('input', {
      type: 'search', name: 'q', placeholder: t().search, 'aria-label': t().search,
      value: state.query, enterkeyhint: 'search',
      oninput: (e) => { state.query = e.target.value; renderMenuKeepFocus(); },
    }));

  const name = m.shop.name || '';
  fill(app, h('div', { class: 'page' },
    h('header', { class: 'top' },
      h('div', { class: 'avatar', 'aria-hidden': 'true', text: (name.trim()[0] || 'K').toUpperCase() }),
      h('div', { class: 'titles' },
        h('h1', { text: name }),
        whereLine(m.table ? m.table.name : null, !m.table && m.tableTokenValid)),
      langButton()),
    notices,
    search,
    m.categories.length > 1 ? h('nav', { class: 'cats', 'aria-label': t().all },
      [null, ...m.categories].map((c) => h('button', {
        class: 'chip', type: 'button', 'aria-pressed': String(state.category === (c ? c.id : null)),
        onclick: () => { state.category = c ? c.id : null; renderMenu(); },
      }, c ? txt(c.name) : t().all))) : null,
    m.items.length === 0 ? h('p', { class: 'empty', text: t().emptyMenu })
      : sections.length ? sections : h('p', { class: 'empty', text: t().nothing })),
  cartBar());
}

function renderMenuKeepFocus() {
  const pos = document.activeElement?.selectionStart;
  renderMenu();
  const s = app.querySelector('.search input');
  if (s) { s.focus(); if (pos != null) s.setSelectionRange(pos, pos); }
}

function safeImgUrl(url) {
  if (typeof url !== 'string') return null;
  const s = url.trim();
  return /^(\/|https?:\/\/)/.test(s) ? s : null;
}

function placeholderGlyph(size = 24) {
  const ns = 'http://www.w3.org/2000/svg';
  const svg = document.createElementNS(ns, 'svg');
  svg.setAttribute('viewBox', '0 0 24 24');
  svg.setAttribute('width', String(size));
  svg.setAttribute('height', String(size));
  svg.setAttribute('fill', 'none');
  svg.setAttribute('stroke', 'currentColor');
  svg.setAttribute('stroke-width', '1.6');
  svg.setAttribute('stroke-linecap', 'round');
  svg.setAttribute('stroke-linejoin', 'round');
  svg.setAttribute('aria-hidden', 'true');
  const p = document.createElementNS(ns, 'path');
  p.setAttribute('d', 'M5 10h11v4a5.5 5.5 0 0 1-11 0v-4Zm11 1h2a2 2 0 0 1 0 4h-2M4 19h13');
  svg.append(p);
  return svg;
}

/** Photo box. kind: 'card' (menu grid), 'hero' (item sheet), 'mini' (order lines). */
function thumbEl(url, alt, kind = 'card') {
  const safe = safeImgUrl(url);
  const glyph = kind === 'hero' ? 44 : kind === 'mini' ? 20 : 32;
  const box = h('div', { class: `thumb ${kind}` });
  if (!safe) {
    box.classList.add('is-empty');
    box.append(placeholderGlyph(glyph));
    return box;
  }
  const img = h('img', {
    src: safe, alt: alt || '', loading: kind === 'hero' ? 'eager' : 'lazy', decoding: 'async',
  });
  img.addEventListener('load', () => box.classList.add('loaded'));
  img.addEventListener('error', () => {
    box.classList.add('is-empty');
    img.remove();
    if (!box.firstChild) box.append(placeholderGlyph(glyph));
  });
  box.append(img);
  return box;
}

const qtyInCart = (itemId) => state.cart.filter((l) => l.itemId === itemId)
  .reduce((a, l) => a + l.quantity, 0);

function itemCard(i) {
  const rate = state.menu.shop.khrPerUsd;
  const sold = !i.available;
  const can = !sold && canOrder();
  const name = txt(i.name);
  const n = qtyInCart(i.id);
  const label = [name, usd(i.priceCents), sold ? t().soldOut : null, n ? t().inOrder(n) : null]
    .filter(Boolean).join(', ');
  return h('button', {
    class: `card${sold ? ' soldout' : ''}`, type: 'button', disabled: !can,
    'aria-label': label, onclick: () => openItem(i),
  },
  h('div', { class: 'card-media' },
    thumbEl(i.imageUrl, '', 'card'),
    sold ? h('span', { class: 'soldout-pill', text: t().soldOut }) : null,
    can ? h('span', { class: `add${n ? ' has' : ''}`, 'aria-hidden': 'true' },
      n ? String(n) : icon('plus', 18, 2.2)) : null),
  h('div', { class: 'card-body', 'aria-hidden': 'true' },
    h('div', { class: 'card-name', text: name }),
    h('div', { class: 'card-price' },
      h('strong', { text: usd(i.priceCents) }),
      h('span', { class: 'khr', text: khr(i.priceCents, rate) }))));
}

function cartBar() {
  if (!cartCount() || !canOrder()) return null;
  return h('div', { class: 'bar' }, h('div', { class: 'inner' },
    h('button', { class: 'cart-btn', type: 'button', onclick: openCart },
      h('span', { class: 'count', role: 'status', 'aria-label': t().inOrder(cartCount()), text: String(cartCount()) }),
      h('span', { class: 'grow', text: t().viewOrder }),
      h('span', { class: 'sum', text: usd(cartTotal()) }))));
}

// ---------------------------------------------------------------- sheets

function openSheet(title, body, foot, { media = null } = {}) {
  const prev = document.activeElement;
  const close = () => {
    backdrop.remove();
    document.removeEventListener('keydown', onKey);
    document.body.style.overflow = '';
    if (prev && prev.focus) prev.focus();
  };
  const onKey = (e) => { if (e.key === 'Escape') close(); };
  const closeBtn = h('button', {
    class: `close${media ? ' floating' : ''}`, type: 'button', 'aria-label': t().close, onclick: close,
  }, icon('close', 18, 2));
  const sheet = h('div', { class: `sheet${media ? ' has-media' : ''}`, role: 'dialog', 'aria-modal': 'true', 'aria-label': title },
    media ? closeBtn : h('div', { class: 'sheet-head' }, h('h2', { text: title }), closeBtn),
    h('div', { class: 'sheet-body' }, media ? h('div', { class: 'sheet-media' }, media) : null, body),
    foot ? h('div', { class: 'sheet-foot' }, foot) : null);
  const backdrop = h('div', { class: 'backdrop', onclick: (e) => { if (e.target === backdrop) close(); } }, sheet);
  fill(sheetRoot, backdrop);
  document.addEventListener('keydown', onKey);
  document.body.style.overflow = 'hidden';
  closeBtn.focus();
  return close;
}

function stepper(value, min, max, onChange, label, small = false) {
  return h('div', { class: `stepper${small ? ' small' : ''}`, role: 'group', 'aria-label': label },
    h('button', { type: 'button', 'aria-label': t().less, disabled: value <= min, onclick: () => onChange(value - 1) }, '−'),
    h('span', { 'aria-live': 'polite', text: String(value) }),
    h('button', { type: 'button', 'aria-label': t().more, disabled: value >= max, onclick: () => onChange(value + 1) }, '+'));
}

/** "Add a note" link that opens into a text box (keeps sheets short). */
function noteToggle(field, label) {
  const wrap = h('div', { class: 'note-wrap' });
  const show = () => {
    fill(wrap, h('label', { class: 'field-label', for: field.id, text: label }), field);
    field.focus();
  };
  if (field.value) fill(wrap, h('label', { class: 'field-label', for: field.id, text: label }), field);
  else fill(wrap, h('button', { class: 'link-btn', type: 'button', onclick: show }, icon('note', 18), t().addNote));
  return wrap;
}

function optionNames(item, choices) {
  return (item.groups || []).flatMap((g) => (choices[g.id] || [])
    .map((id) => txt(g.choices.find((c) => c.id === id)?.name))).filter(Boolean);
}

function openItem(item) {
  const rate = state.menu.shop.khrPerUsd;
  const sel = {};
  for (const g of item.groups || []) {
    sel[g.id] = g.choices.filter((c) => c.isDefault && c.available !== false)
      .map((c) => c.id).slice(0, g.maxSelect);
  }
  let qty = 1;
  const hasPhoto = Boolean(safeImgUrl(item.imageUrl));
  const media = hasPhoto ? thumbEl(item.imageUrl, txt(item.name), 'hero') : null;
  const note = h('textarea', { class: 'field', rows: '2', maxlength: '200', placeholder: t().instructionsHint, id: 'item-note' });
  const noteBlock = noteToggle(note, t().instructions);
  const body = h('div');
  const foot = h('div', { class: 'foot-row' });
  let close;

  const complete = () => (item.groups || []).every((g) => sel[g.id].length >= g.minSelect);

  function toggle(g, c) {
    const list = sel[g.id];
    if (g.maxSelect === 1) sel[g.id] = [c.id];
    else if (list.includes(c.id)) list.splice(list.indexOf(c.id), 1);
    else if (list.length < g.maxSelect) list.push(c.id);
    draw();
  }

  function draw() {
    const desc = txt(item.description);
    fill(body,
      h('div', { class: 'item-head' },
        hasPhoto ? h('h2', { class: 'item-name', text: txt(item.name) }) : null,
        h('div', { class: 'item-price' },
          h('strong', { text: usd(item.priceCents) }),
          h('span', { class: 'khr', text: khr(item.priceCents, rate) })),
        desc ? h('p', { class: 'item-desc', text: desc }) : null),
      (item.groups || []).map((g) => {
        const need = g.minSelect > 0 && sel[g.id].length < g.minSelect;
        const single = g.maxSelect === 1;
        return h('div', { class: 'opt' },
          h('div', { class: 'opt-head' },
            h('span', { class: 't', text: txt(g.name) }),
            h('span', { class: `req${need ? ' need' : ''}`,
              text: g.minSelect > 0 ? t().required : (single ? t().optional : t().pickUpTo(g.maxSelect)) })),
          h('div', { class: 'opt-chips', role: single ? 'radiogroup' : 'group', 'aria-label': txt(g.name) },
            g.choices.map((c) => {
              const on = sel[g.id].includes(c.id);
              const full = !single && !on && sel[g.id].length >= g.maxSelect;
              return h('button', {
                class: 'opt-chip', type: 'button', role: single ? 'radio' : 'checkbox',
                'aria-checked': String(on), disabled: c.available === false || full,
                onclick: () => toggle(g, c),
              },
              on ? icon('check', 15, 2.4) : null,
              h('span', { text: txt(c.name) }),
              c.priceDeltaCents > 0 ? h('span', { class: 'extra', text: `+${usd(c.priceDeltaCents)}` }) : null);
            })));
      }),
      noteBlock);
    const ok = complete();
    fill(foot,
      stepper(qty, 1, 99, (v) => { qty = v; draw(); }, txt(item.name)),
      h('button', {
        class: 'primary center grow', type: 'button', disabled: !ok,
        onclick: () => {
          state.cart.push({ itemId: item.id, choices: Object.fromEntries(
            Object.entries(sel).filter(([, v]) => v.length).map(([k, v]) => [k, [...v]])),
          note: note.value.trim(), quantity: qty });
          saveCart();
          close();
          renderMenu();
        },
      }, ok ? t().addPrice(usd(unitPrice(item, sel) * qty)) : t().chooseRequired));
  }
  draw();
  close = openSheet(txt(item.name), body, foot, { media });
}

function openCart() {
  const rate = state.menu.shop.khrPerUsd;
  const online = !state.menu.table;
  const name = h('input', { class: 'field', id: 'c-name', maxlength: '60', autocomplete: 'name', value: store.get('kbi_name') || '' });
  const phone = h('input', { class: 'field', id: 'c-phone', type: 'tel', maxlength: '20', autocomplete: 'tel', inputmode: 'tel' });
  const note = h('textarea', { class: 'field', id: 'c-note', rows: '2', maxlength: '200' });
  const noteBlock = noteToggle(note, t().note);
  const body = h('div');
  const foot = h('div', { class: 'foot-row' });
  let busy = false;
  let close;

  function draw() {
    if (!state.cart.length) { close(); renderMenu(); return; }
    fill(body,
      whereLine(state.menu.table ? state.menu.table.name : null, online),
      h('div', { class: 'group' }, state.cart.map((l, idx) => {
        const item = itemById(l.itemId);
        const opts = optionNames(item, l.choices);
        return h('div', { class: 'cart-line' },
          thumbEl(item.imageUrl, '', 'mini'),
          h('div', { class: 'main' },
            h('div', { class: 'n', text: txt(item.name) }),
            opts.length ? h('div', { class: 'meta', text: opts.join(' · ') }) : null,
            l.note ? h('div', { class: 'meta' }, icon('note', 13), ` ${l.note}`) : null,
            h('div', { class: 'line-foot' },
              h('strong', { text: usd(lineTotal(l)) }),
              stepper(l.quantity, 0, 99, (v) => {
                if (v <= 0) state.cart.splice(idx, 1); else l.quantity = v;
                saveCart(); draw();
              }, txt(item.name), true))));
      })),
      h('button', { class: 'link-btn', type: 'button', onclick: () => { close(); renderMenu(); } },
        icon('plus', 18), t().addMore),
      h('div', { class: 'summary' },
        h('span', { text: t().total }),
        h('div', { class: 'amounts' },
          h('strong', { text: usd(cartTotal()) }),
          h('span', { class: 'khr', text: khr(cartTotal(), rate) }))),
      online ? h('div', { class: 'fields' },
        h('label', { class: 'field-label need', for: 'c-name', text: t().name }), name,
        h('label', { class: 'field-label', for: 'c-phone', text: `${t().phone} (${t().optional})` }), phone) : null,
      noteBlock,
      h('p', { class: 'fineprint', text: t().priceNote }));
    fill(foot, h('button', {
      class: 'primary center grow', type: 'button', disabled: busy, onclick: place,
    }, busy ? t().placing : t().placeOrderTotal(usd(cartTotal()))));
  }

  async function place() {
    if (busy) return;
    if (online && !name.value.trim()) { toast(t().errors.nameRequired); name.focus(); return; }
    busy = true; draw();
    let key = store.sget(checkoutKey());
    if (!key) { key = newKey(); store.sset(checkoutKey(), key); }
    try {
      const r = await rpc('place_order', {
        p_public_id: route.shop,
        p_idempotency_key: key,
        p_lines: state.cart.map((l) => ({ itemId: l.itemId, quantity: l.quantity, choices: l.choices, note: l.note })),
        p_table_token: route.token || null,
        p_note: note.value.trim(),
        p_customer_name: name.value.trim(),
        p_customer_phone: phone.value.trim(),
      });
      if (online) store.set('kbi_name', name.value.trim());
      store.sdel(checkoutKey());
      state.cart = [];
      saveCart();
      rememberOrder({ shop: route.shop, token: route.token, tracking: r.trackingToken, number: r.number, at: Date.now() });
      close();
      history.pushState(null, '', `/o/${encodeURIComponent(r.trackingToken)}`);
      Object.assign(route, { view: 'track', tracking: r.trackingToken });
      render();
    } catch (e) {
      busy = false; draw();
      // Validation errors mean no order was created: a fresh key is safe.
      if (e.code !== 'network') store.sdel(checkoutKey());
      if (e.code === 'itemUnavailable' || e.code === 'itemNotFound' || e.code === 'optionUnavailable') {
        state.menu = null; // reload the menu so sold-out items show
        close();
        toast(errorText(e.code));
        loadMenu();
        return;
      }
      toast(errorText(e.code));
    }
  }

  draw();
  close = openSheet(t().yourOrder, body, foot);
}

// ------------------------------------------------------- tracking + receipt

let pollTimer = null;

function timeText(iso) {
  try {
    const d = new Date(iso);
    if (Number.isNaN(d.getTime())) return '';
    // Numbers only, so the date reads the same in Khmer and English.
    const p = (n) => String(n).padStart(2, '0');
    return `${p(d.getDate())}/${p(d.getMonth() + 1)} · ${p(d.getHours())}:${p(d.getMinutes())}`;
  } catch { return ''; }
}

async function renderTrack() {
  clearTimeout(pollTimer);
  if (!app.querySelector('.receipt')) renderLoading();
  let o;
  try {
    o = await rpc('get_order_status', { p_tracking_token: route.tracking });
  } catch (e) {
    if (e.code === 'notConfigured') return renderProblem(t().notConfigured);
    pollTimer = setTimeout(renderTrack, 10000);
    if (!app.querySelector('.receipt')) renderProblem(t().network, null, renderTrack);
    return;
  }
  if (!o) return renderProblem(t().trackMissing);
  const no = `#${String(o.number).padStart(3, '0')}`;
  document.title = `${no} · ${o.shopName || ''}`;

  const flow = ['newOrder', 'accepted', 'preparing', 'ready',
    o.fulfillment === 'dineIn' ? 'served' : 'completed'];
  const bad = o.status === 'rejected' || o.status === 'cancelled';
  const reached = o.status === 'completed' && o.fulfillment === 'dineIn'
    ? flow.length - 1 : flow.indexOf(o.status);
  const finished = !bad && reached >= flow.indexOf('ready');
  const remembered = recentOrders().find((x) => x.tracking === route.tracking);
  const rate = o.khrPerUsd || (state.menu && state.menu.shop.khrPerUsd) || 0;

  fill(app, h('div', { class: 'page' },
    h('header', { class: 'top' },
      h('div', { class: 'avatar', 'aria-hidden': 'true', text: ((o.shopName || '').trim()[0] || 'K').toUpperCase() }),
      h('div', { class: 'titles' },
        h('h1', { text: o.shopName || '' }),
        whereLine(o.tableName, !o.tableName)),
      langButton()),
    h('section', { class: `status-card${bad ? ' bad' : finished ? ' ok' : ''}`, 'aria-live': 'polite' },
      h('div', { class: 'status-icon' }, icon(bad ? 'xcircle' : finished ? 'check' : 'clock', 26, 2)),
      h('div', { class: 'status-text', text: t().status[o.status] || o.status }),
      bad ? null : h('div', {
        class: 'progress', role: 'progressbar', 'aria-valuemin': '1', 'aria-valuemax': String(flow.length),
        'aria-valuenow': String(reached + 1), 'aria-valuetext': t().step[flow[reached]] || '',
      }, flow.map((_, i) => h('span', { class: i <= reached ? 'on' : '' }))),
      bad ? null : h('div', { class: 'progress-labels', 'aria-hidden': 'true' },
        flow.map((s, i) => h('span', { class: i === reached ? 'now' : '', text: t().step[s] })))),
    h('section', { class: 'receipt', 'aria-label': t().receipt },
      h('div', { class: 'receipt-head' },
        h('div', {}, h('div', { class: 'muted', text: t().receipt }), h('div', { class: 'no', text: no })),
        h('div', { class: 'muted right', text: timeText(o.createdAt) })),
      h('div', { class: 'dash', 'aria-hidden': 'true' }),
      o.lines.map((l) => h('div', { class: 'r-line' },
        h('span', { class: 'q', text: `${l.quantity}×` }),
        h('div', { class: 'main' },
          h('div', { text: txt(l.name) }),
          l.options && l.options.length ? h('div', { class: 'meta', text: l.options.map(txt).join(' · ') }) : null,
          l.note ? h('div', { class: 'meta' }, icon('note', 13), ` ${l.note}`) : null),
        typeof l.totalCents === 'number' ? h('span', { class: 'amt', text: usd(l.totalCents) }) : null)),
      h('div', { class: 'dash', 'aria-hidden': 'true' }),
      h('div', { class: 'r-total' },
        h('span', { text: t().total }),
        h('div', { class: 'amounts' },
          h('strong', { text: usd(o.totalCents) }),
          rate ? h('span', { class: 'khr', text: khr(o.totalCents, rate) }) : null)),
      h('p', { class: 'r-foot', text: t().thanks })),
    bad || o.status === 'completed' ? null : h('p', { class: 'fineprint center', text: t().trackHint }),
    remembered ? h('a', {
      class: 'secondary-btn',
      href: `/m/${encodeURIComponent(remembered.shop)}${remembered.token ? `?t=${encodeURIComponent(remembered.token)}` : ''}`,
    }, icon('plus', 18), t().orderMore) : null));

  if (!['completed', 'rejected', 'cancelled'].includes(o.status)) {
    pollTimer = setTimeout(renderTrack, 8000);
  }
}

document.addEventListener('visibilitychange', () => {
  if (document.visibilityState === 'visible' && route.view === 'track') renderTrack();
});
window.addEventListener('popstate', () => {
  Object.assign(route, { view: undefined, tracking: undefined }, parseRoute());
  fill(sheetRoot, );
  render();
});

render();
