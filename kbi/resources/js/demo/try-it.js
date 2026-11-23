/*
 * Homepage "Try it" (views/site/partials/try-it.blade.php): three hands-on demos on sample data.
 *   kbiTryIt     — tabs with a sliding pill; clicking "Dashboard" also pops the dashboard open.
 *   kbiLedger    — add/remove sales and expenses; totals glide to their new values.
 *   kbiMenu      — a guest at table 4 orders and sends it to the kitchen.
 *   kbiDashboard — the full sample dashboard grows out of its preview card (native <dialog>): totals count
 *                  up, the smooth revenue line draws itself, profit and top sellers settle in.
 * Pure rules live in money.js, ledger.js, cart.js and dashboard.js (unit tested). Reduced motion: no
 * growing, drawing or counting — everything simply appears.
 */
import { formatMoney } from './money.js';
import { ledgerTotals, validateEntry } from './ledger.js';
import { addItem, removeItem, cartSummary } from './cart.js';
import { rangeData, profitRows, topSellers, niceMax, chartPoints, smoothPath, areaPath, nearestIndex, dayDates, formatChartDate } from './dashboard.js';
import { keyTarget } from '../solutions/motion.js';

const SVG = 'http://www.w3.org/2000/svg';
const prefersReducedMotion = () => window.matchMedia('(prefers-reduced-motion: reduce)').matches;
const easeOut = (x) => 1 - (1 - x) ** 3;

/** Animates 0 → 1 over `ms`, calling `draw(t)` each frame (once with 1 when motion is reduced). Returns a cancel function. */
function tween(ms, draw) {
    if (prefersReducedMotion() || ms <= 0) {
        draw(1);
        return () => {};
    }
    let frame = 0;
    const start = performance.now();
    const step = (now) => {
        const t = Math.min(1, (now - start) / ms);
        draw(easeOut(t));
        if (t < 1) frame = requestAnimationFrame(step);
    };
    frame = requestAnimationFrame(step);
    return () => cancelAnimationFrame(frame);
}

document.addEventListener('alpine:init', () => {
    const Alpine = window.Alpine;

    Alpine.data('kbiTryIt', () => {
        let cleanup = () => {};
        return {
            init() { cleanup = mountTabs(this.$el); },
            destroy() { cleanup(); },
        };
    });

    Alpine.data('kbiLedger', () => {
        let nextId = 1, cancel = () => {}, current = null;
        return {
            rows: [], kind: 'sale', desc: '', amount: '', error: null,
            shown: { in: '', out: '', diff: '' },
            init() {
                const seed = JSON.parse(this.$root.dataset.rows || '[]');
                this.rows = seed.map(([desc, kind, cents, time]) => ({ id: nextId++, desc, kind, cents, time, fresh: false })).reverse();
                current = this.totals;
                this.paint(current);
                this.$watch('rows', () => this.glide());
            },
            /** Typing in the field that was wrong clears its message (input events run before submit, unlike $watch). */
            edited(field) {
                if (this.error === field) this.error = null;
            },
            get totals() { return ledgerTotals(this.rows); },
            get errorText() {
                if (this.error === 'desc') return this.$root.dataset.errorDesc;
                return this.error === 'amount' ? this.$root.dataset.errorAmount : '';
            },
            money(cents) { return formatMoney(cents, { sign: true }); },
            paint(v) {
                this.shown = { in: formatMoney(Math.round(v.inCents)), out: formatMoney(Math.round(v.outCents)), diff: formatMoney(Math.round(v.diffCents)) };
            },
            glide() {
                const from = { ...current }, to = this.totals;
                cancel();
                cancel = tween(520, (t) => {
                    current = {
                        inCents: from.inCents + (to.inCents - from.inCents) * t,
                        outCents: from.outCents + (to.outCents - from.outCents) * t,
                        diffCents: from.diffCents + (to.diffCents - from.diffCents) * t,
                    };
                    this.paint(current);
                });
            },
            add() {
                const entry = validateEntry({ desc: this.desc, amount: this.amount });
                if (!entry.ok) {
                    this.error = entry.error;
                    this.$root.querySelector(entry.error === 'desc' ? '#ledger-desc' : '#ledger-amount')?.focus();
                    return;
                }
                const id = nextId++;
                this.rows.unshift({ id, desc: entry.desc, kind: this.kind, cents: entry.cents, time: this.$root.dataset.justNow, fresh: true });
                if (this.rows.length > 30) this.rows.pop();
                this.desc = '';
                this.amount = '';
                this.error = null;
                this.$root.querySelector('#ledger-desc')?.focus();
                setTimeout(() => { const row = this.rows.find((r) => r.id === id); if (row) row.fresh = false; }, 1400);
            },
            remove(id) {
                this.rows = this.rows.filter((r) => r.id !== id);
                this.$root.querySelector('#ledger-desc')?.focus();
            },
        };
    });

    Alpine.data('kbiMenu', () => ({
        cat: 'all', cart: {}, sheet: false, sent: false, orderNo: 1050, sentLabel: '', items: [],
        init() { this.items = JSON.parse(this.$root.dataset.items || '[]'); },
        get summary() { return cartSummary(this.cart, this.items); },
        get lines() {
            return this.items.filter((i) => this.qty(i.id)).map((i) => ({ id: i.id, name: i.name, qty: this.qty(i.id), cents: this.qty(i.id) * i.cents }));
        },
        qty(id) { return this.cart[id] ?? 0; },
        money(cents) { return formatMoney(cents); },
        add(id) {
            const before = this.summary.count;
            this.cart = addItem(this.cart, id);
            if (this.summary.count > before && !prefersReducedMotion()) {
                this.$root.querySelector('.phone-cart')?.animate([{ transform: 'scale(1)' }, { transform: 'scale(1.035)' }, { transform: 'scale(1)' }], { duration: 280, easing: 'ease-out' });
            }
        },
        remove(id) {
            this.cart = removeItem(this.cart, id);
            if (!this.summary.count) this.sheet = false;
        },
        send() {
            this.sheet = false;
            this.sentLabel = (this.$root.dataset.sent || '').replace(':n', String(this.orderNo));
            this.sent = true;
        },
        reset() {
            this.cart = {};
            this.sent = false;
            this.orderNo += 1;
        },
    }));

    Alpine.data('kbiDashboard', () => {
        let cleanup = () => {};
        return {
            init() { cleanup = mountDashboard(this.$el); },
            destroy() { cleanup(); },
        };
    });
});

/** Tabs: a pill slides under the chosen tab; arrows/Home/End move between tabs (they never open the dashboard). */
function mountTabs(root) {
    const tablist = root.querySelector('.try-tabs');
    const pill = tablist?.querySelector('.try-tabs-pill');
    const tabs = tablist ? [...tablist.querySelectorAll('[role="tab"]')] : [];
    if (!tabs.length) return () => {};
    const panelOf = (tab) => document.getElementById(tab.getAttribute('aria-controls'));
    let active = Math.max(0, tabs.findIndex((t) => t.getAttribute('aria-selected') === 'true'));

    const placePill = () => {
        const tab = tabs[active];
        pill.style.setProperty('--x', `${tab.offsetLeft}px`);
        pill.style.setProperty('--w', `${tab.offsetWidth}px`);
    };

    function select(index, { focus = false } = {}) {
        if (index !== active) {
            panelOf(tabs[active]).hidden = true;
            const next = panelOf(tabs[index]);
            next.hidden = false;
            next.classList.remove('is-entering');
            void next.offsetWidth;   // restart the entrance animation
            next.classList.add('is-entering');
        }
        active = index;
        tabs.forEach((t, i) => {
            t.setAttribute('aria-selected', String(i === index));
            t.tabIndex = i === index ? 0 : -1;
        });
        placePill();
        if (focus) tabs[index].focus();
    }

    const onClick = (e) => {
        const tab = e.target.closest('[role="tab"]');
        if (!tab) return;
        select(tabs.indexOf(tab));
        if (tab.dataset.tab === 'dash') {
            // Let the preview card lay out first: the dashboard grows out of it.
            requestAnimationFrame(() => requestAnimationFrame(() => panelOf(tab).dispatchEvent(new CustomEvent('kbi-open-dashboard', { detail: { opener: tab } }))));
        }
    };
    const onKey = (e) => {
        const target = keyTarget(e.key, active, tabs.length);
        if (target === null) return;
        e.preventDefault();
        select(target, { focus: true });
    };
    tablist.addEventListener('click', onClick);
    tablist.addEventListener('keydown', onKey);
    const resize = new ResizeObserver(placePill);
    resize.observe(tablist);
    placePill();
    document.fonts?.ready.then(placePill);
    requestAnimationFrame(() => root.classList.add('is-ready'));   // the pill only glides after its first placement

    return () => {
        resize.disconnect();
        tablist.removeEventListener('click', onClick);
        tablist.removeEventListener('keydown', onKey);
    };
}

/** The pop-up sample dashboard. */
function mountDashboard(root) {
    const dialog = root.querySelector('.dash-dialog');
    if (!dialog || typeof dialog.showModal !== 'function') return () => {};
    const $ = (sel) => dialog.querySelector(sel);
    const panel = $('.dash-panel'), origin = root.querySelector('[data-origin]'), openButton = root.querySelector('.dash-open');
    const chart = $('[data-chart]'), svg = chart.querySelector('svg');
    const el = {
        grid: $('[data-grid]'), area: $('[data-area]'), line: $('[data-line]'), guide: $('[data-guide]'), dot: $('[data-dot]'), pulse: $('[data-pulse]'),
        tip: $('[data-tip]'), tipAmount: $('[data-tip-amount]'), tipDate: $('[data-tip-date]'), summary: $('[data-summary]'), pl: $('[data-pl]'), top: $('[data-top]'),
    };
    const kpi = Object.fromEntries([...dialog.querySelectorAll('[data-kpi]')].map((n) => [n.dataset.kpi, n]));
    const labels = JSON.parse(root.dataset.labels || '{}');
    const names = JSON.parse(root.dataset.names || '{}');
    const locale = root.dataset.locale || 'en-US';
    const todayLabel = root.dataset.today || 'Today';
    const images = el.top.dataset.images;
    const tipDate = (d) => formatChartDate(d, 'tip', locale);
    const axisDate = (d) => formatChartDate(d, 'axis', locale);
    const weekday = (d) => formatChartDate(d, 'weekday', locale);
    const count = new Intl.NumberFormat('en-US');
    const axisMoney = new Intl.NumberFormat('en-US', { style: 'currency', currency: 'USD', maximumFractionDigits: 0 });

    let range = '30d', isOpen = false, closing = false, opener = null, geo = null, shownIndex = null, closeTimer = 0;
    let kpiNow = { revenue: 0, orders: 0, average: 0, net: 0 };
    let cancels = [], drawTimer = 0;
    const cancelAll = () => { cancels.forEach((c) => c()); cancels = []; clearTimeout(drawTimer); };

    drawSparkline();

    // ---------- open / close ----------
    function open(from) {
        if (isOpen) return;
        isOpen = true;
        closing = false;
        clearTimeout(closeTimer);
        opener = from || openButton;
        lockScroll();
        dialog.showModal();
        dialog.classList.remove('is-closing', 'is-open');
        resetContent();
        const still = prefersReducedMotion();
        const from_ = origin.getBoundingClientRect();
        if (!still && from_.width > 0) {
            const to = panel.getBoundingClientRect();
            panel.style.transition = 'none';
            panel.style.transform = `translate(${from_.left + from_.width / 2 - (to.left + to.width / 2)}px, ${from_.top + from_.height / 2 - (to.top + to.height / 2)}px) scale(${from_.width / to.width}, ${from_.height / to.height})`;
            void panel.offsetWidth;
            panel.style.transition = '';
        }
        requestAnimationFrame(() => {
            panel.style.transform = '';
            dialog.classList.add('is-open');
        });
        panel.focus({ preventScroll: true });
        fill({ animate: !still, delay: still ? 0 : 320 });
    }

    function close() {
        if (!isOpen || closing) return;
        closing = true;
        cancelAll();
        dialog.classList.remove('is-open');
        dialog.classList.add('is-closing');
        if (prefersReducedMotion()) return finish();
        const to = origin.getBoundingClientRect(), from = panel.getBoundingClientRect();
        if (to.width > 0 && to.bottom > 0 && to.top < innerHeight) {
            panel.style.transform = `translate(${to.left + to.width / 2 - (from.left + from.width / 2)}px, ${to.top + to.height / 2 - (from.top + from.height / 2)}px) scale(${to.width / from.width}, ${to.height / from.height})`;
        } else {
            panel.style.transform = 'scale(0.96)';
        }
        closeTimer = setTimeout(finish, 380);
    }

    function finish() {
        clearTimeout(closeTimer);
        isOpen = false;   // before close(): its 'close' event must not run this again
        closing = false;
        cancelAll();
        if (dialog.open) dialog.close();
        dialog.classList.remove('is-closing', 'is-open');
        panel.style.transform = '';
        unlockScroll();
        opener?.focus({ preventScroll: true });
    }

    function lockScroll() {
        const gap = innerWidth - document.documentElement.clientWidth;
        document.documentElement.style.overflow = 'hidden';
        if (gap > 0) document.body.style.paddingRight = `${gap}px`;
    }
    function unlockScroll() {
        document.documentElement.style.overflow = '';
        document.body.style.paddingRight = '';
    }

    // ---------- content ----------
    function resetContent() {
        cancelAll();
        kpiNow = { revenue: 0, orders: 0, average: 0, net: 0 };
        hidePoint();
        geo = null;   // the chart is laid out afresh once the panel has grown (no flash of the old line)
        el.line.setAttribute('d', '');
        el.area.setAttribute('d', '');
        chart.classList.remove('is-drawn');
    }

    /** KPIs, chart, profit and top sellers for the current range. */
    function fill({ animate, delay = 0 }) {
        const data = rangeData(range);
        const net = profitRows(range).find((r) => r.key === 'net').cents;
        const target = { revenue: data.revenue, orders: data.orders, average: data.average, net };
        const from = { ...kpiNow };
        const paint = (v) => {
            kpi.revenue.textContent = formatMoney(Math.round(v.revenue));
            kpi.orders.textContent = count.format(Math.round(v.orders));
            kpi.average.textContent = formatMoney(Math.round(v.average));
            kpi.net.textContent = formatMoney(Math.round(v.net));
        };
        const run = () => {
            cancels.push(tween(animate ? 950 : 0, (t) => {
                kpiNow = Object.fromEntries(Object.keys(target).map((k) => [k, from[k] + (target[k] - from[k]) * t]));
                paint(kpiNow);
            }));
            layoutChart({ draw: animate });
            buildProfit(animate);
            buildTop(animate);
        };
        if (delay) {
            paint(from);
            drawTimer = setTimeout(run, delay);
        } else {
            run();
        }
        el.summary.textContent = summaryText(data);
    }

    function summaryText(data) {
        const dates = dayDates(data.days.length);
        let best = 0;
        data.days.forEach((d, i) => { if (d.cents > data.days[best].cents) best = i; });
        return (labels.summary || '')
            .replace(':days', String(data.days.length))
            .replace(':total', formatMoney(data.revenue))
            .replace(':best', formatMoney(data.days[best].cents))
            .replace(':date', best === data.days.length - 1 ? todayLabel : tipDate(dates[best]))
            .replace(':today', formatMoney(data.days.at(-1).cents));
    }

    // ---------- chart ----------
    const LEFT = 52, PAD_TOP = 16, PAD_BOTTOM = 34;

    function layoutChart({ draw }) {
        const w = chart.clientWidth, h = chart.clientHeight;
        if (!w || !h) return;
        const { days } = rangeData(range);
        const values = days.map((d) => d.cents);
        const max = niceMax(Math.max(...values));
        const points = chartPoints(values, { width: w - LEFT, height: h, padX: 14, padTop: PAD_TOP, padBottom: PAD_BOTTOM, max })
            .map((p) => ({ x: p.x + LEFT, y: p.y }));
        const baseY = h - PAD_BOTTOM;
        geo = { w, h, points, baseY, days, dates: dayDates(days.length) };
        svg.setAttribute('viewBox', `0 0 ${w} ${h}`);
        svg.setAttribute('width', String(w));
        svg.setAttribute('height', String(h));

        // grid + y labels (every fifth of the friendly top)
        el.grid.replaceChildren();
        for (let k = 0; k <= 5; k++) {
            const value = (max * k) / 5;
            const y = PAD_TOP + (1 - value / max) * (h - PAD_TOP - PAD_BOTTOM);
            el.grid.append(svgEl('line', { x1: LEFT, x2: w - 6, y1: y, y2: y, class: k === 0 ? 'is-base' : '' }));
            el.grid.append(svgEl('text', { x: LEFT - 12, y, class: 'dash-y' }, axisMoney.format(value / 100)));
        }
        // x labels: every day for a week, five (three on narrow charts) evenly spread for a month; the last is "Today"
        const n = days.length;
        const picks = n <= 7 ? [...Array(n).keys()]
            : w < 520 ? [0, Math.round((n - 1) / 2), n - 1]
            : [0, Math.round((n - 1) / 4), Math.round((n - 1) / 2), Math.round((3 * (n - 1)) / 4), n - 1];
        picks.forEach((i, j) => {
            const anchor = n > 7 && j === 0 ? 'start' : n > 7 && i === n - 1 ? 'end' : 'middle';
            const text = i === n - 1 ? todayLabel : n <= 7 ? weekday(geo.dates[i]) : axisDate(geo.dates[i]);
            el.grid.append(svgEl('text', { x: points[i].x, y: h - 10, class: 'dash-x', 'text-anchor': anchor }, text));
        });

        el.line.setAttribute('d', smoothPath(points));
        el.area.setAttribute('d', areaPath(points, baseY));
        const last = points.at(-1);
        for (const c of [el.dot, el.pulse]) { c.setAttribute('cx', last.x); c.setAttribute('cy', last.y); }
        if (shownIndex !== null) showPoint(Math.min(shownIndex, n - 1));

        if (!draw) {
            el.line.style.transition = 'none';
            el.line.style.strokeDasharray = '';
            el.line.style.strokeDashoffset = '';
            el.area.style.transition = 'none';
            el.area.style.opacity = '1';
            chart.classList.add('is-drawn');
            return;
        }
        chart.classList.remove('is-drawn');
        const length = el.line.getTotalLength();
        el.line.style.transition = 'none';
        el.line.style.strokeDasharray = `${length} ${length}`;
        el.line.style.strokeDashoffset = String(length);
        el.area.style.transition = 'none';
        el.area.style.opacity = '0';
        void el.line.getBoundingClientRect();
        el.line.style.transition = 'stroke-dashoffset 1300ms cubic-bezier(0.65, 0, 0.35, 1)';
        el.line.style.strokeDashoffset = '0';
        el.area.style.transition = 'opacity 800ms ease 600ms';
        el.area.style.opacity = '1';
        const timer = setTimeout(() => {
            el.line.style.transition = 'none';
            el.line.style.strokeDasharray = '';
            el.line.style.strokeDashoffset = '';
            chart.classList.add('is-drawn');
        }, 1320);
        cancels.push(() => clearTimeout(timer));
    }

    function svgEl(name, attrs, text) {
        const node = document.createElementNS(SVG, name);
        for (const [k, v] of Object.entries(attrs)) if (v !== '') node.setAttribute(k, String(v));
        if (text !== undefined) node.textContent = text;
        return node;
    }

    function showPoint(i) {
        if (!geo) return;
        shownIndex = i;
        const p = geo.points[i], day = geo.days[i];
        el.guide.setAttribute('x1', p.x); el.guide.setAttribute('x2', p.x);
        el.guide.setAttribute('y1', PAD_TOP); el.guide.setAttribute('y2', geo.baseY);
        el.dot.setAttribute('cx', p.x); el.dot.setAttribute('cy', p.y);
        el.tipAmount.textContent = formatMoney(day.cents);
        el.tipDate.textContent = `${i === geo.days.length - 1 ? todayLabel : tipDate(geo.dates[i])} · ${(labels.orders || ':n').replace(':n', count.format(day.orders))}`;
        el.tip.hidden = false;
        el.tip.classList.toggle('is-below', p.y < el.tip.offsetHeight + 22);
        const half = el.tip.offsetWidth / 2;
        el.tip.style.left = `${Math.min(geo.w - half - 4, Math.max(half + 4, p.x))}px`;
        el.tip.style.top = `${p.y}px`;
        chart.classList.add('is-pointing');
    }

    function hidePoint() {
        shownIndex = null;
        el.tip.hidden = true;
        chart.classList.remove('is-pointing');
        if (geo) {
            const last = geo.points.at(-1);
            el.dot.setAttribute('cx', last.x); el.dot.setAttribute('cy', last.y);
        }
    }

    // ---------- profit + top sellers ----------
    function buildProfit(animate) {
        const rows = profitRows(range);
        const revenue = rows[0].cents;
        el.pl.replaceChildren(...rows.map((row, i) => {
            const li = document.createElement('li');
            li.className = `dash-pl-row is-${row.key}${row.estimate ? ' is-estimate' : ''}`;
            li.style.setProperty('--n', String(i));
            const label = document.createElement('span');
            label.textContent = labels[row.key] || row.key;
            const amount = document.createElement('span');
            amount.className = 'dash-amount';
            const negative = row.key === 'cogs' || row.key === 'expenses';
            amount.textContent = formatMoney(negative ? -row.cents : row.cents);
            const bar = document.createElement('i');
            bar.className = 'dash-bar';
            bar.style.setProperty('--w', `${Math.max(2, (row.cents / revenue) * 100).toFixed(2)}%`);
            li.append(label, amount, bar);
            return li;
        }));
        growBars(el.pl, animate);
    }

    function buildTop(animate) {
        const sellers = topSellers(range);
        const best = sellers[0].cents;
        el.top.replaceChildren(...sellers.map((s, i) => {
            const li = document.createElement('li');
            li.className = 'dash-top-row';
            li.style.setProperty('--n', String(i));
            const img = document.createElement('img');
            img.src = `${images}/${s.id}.webp`;
            img.alt = '';
            img.width = 40;
            img.height = 40;
            img.decoding = 'async';
            const text = document.createElement('span');
            text.className = 'dash-top-text';
            const name = document.createElement('b');
            name.textContent = names[s.id] || s.id;
            const sold = document.createElement('small');
            sold.textContent = (labels.sold || ':n').replace(':n', count.format(s.qty));
            text.append(name, sold);
            const amount = document.createElement('span');
            amount.className = 'dash-amount';
            amount.textContent = formatMoney(s.cents);
            const bar = document.createElement('i');
            bar.className = 'dash-bar';
            bar.style.setProperty('--w', `${((s.cents / best) * 100).toFixed(2)}%`);
            li.append(img, text, amount, bar);
            return li;
        }));
        growBars(el.top, animate);
    }

    function growBars(list, animate) {
        if (!animate) {
            list.classList.add('is-grown');
            return;
        }
        list.classList.remove('is-grown');
        void list.offsetWidth;
        requestAnimationFrame(() => list.classList.add('is-grown'));
    }

    // ---------- preview sparkline ----------
    function drawSparkline() {
        const line = root.querySelector('[data-spark-line]'), area = root.querySelector('[data-spark-area]');
        if (!line) return;
        const values = rangeData('30d').days.map((d) => d.cents);
        const floor = Math.min(...values) * 0.85, top = Math.max(...values) * 1.04;
        const pts = chartPoints(values.map((v) => v - floor), { width: 600, height: 110, padX: 2, padTop: 8, padBottom: 6, max: top - floor });
        line.setAttribute('d', smoothPath(pts));
        area.setAttribute('d', areaPath(pts, 110));
    }

    // ---------- events ----------
    const onOpenEvent = (e) => open(e.detail?.opener);
    const onOriginClick = (e) => { if (!e.target.closest('.dash-open')) open(openButton); };
    const onOpenButton = () => open(openButton);
    const onDialogClick = (e) => {
        if (e.target.closest('[data-close]')) return close();
        const button = e.target.closest('[data-range]');
        if (button && button.dataset.range !== range) {
            range = button.dataset.range;
            dialog.querySelectorAll('[data-range]').forEach((b) => b.setAttribute('aria-pressed', String(b === button)));
            cancelAll();
            hidePoint();
            fill({ animate: !prefersReducedMotion() });
        }
    };
    const onCancel = (e) => { e.preventDefault(); close(); };
    const onClose = () => { if (isOpen) finish(); };   // closed by the browser itself
    const onPointer = (e) => {
        if (!geo) return;
        const x = e.clientX - chart.getBoundingClientRect().left;
        showPoint(nearestIndex(geo.points, x));
    };
    const onLeave = () => hidePoint();
    const onChartKey = (e) => {
        if (!geo) return;
        const lastIndex = geo.points.length - 1;
        const now = shownIndex ?? lastIndex;
        const next = { ArrowLeft: Math.max(0, now - 1), ArrowRight: Math.min(lastIndex, now + 1), Home: 0, End: lastIndex }[e.key];
        if (next === undefined) return;
        e.preventDefault();
        showPoint(next);
    };
    const onChartFocus = () => { if (geo && shownIndex === null) showPoint(geo.points.length - 1); };
    const resize = new ResizeObserver(() => {
        if (isOpen && geo && (chart.clientWidth !== geo.w || chart.clientHeight !== geo.h)) layoutChart({ draw: false });
    });

    root.addEventListener('kbi-open-dashboard', onOpenEvent);
    origin.addEventListener('click', onOriginClick);
    openButton.addEventListener('click', onOpenButton);
    dialog.addEventListener('click', onDialogClick);
    dialog.addEventListener('cancel', onCancel);
    dialog.addEventListener('close', onClose);
    chart.addEventListener('pointermove', onPointer);
    chart.addEventListener('pointerdown', onPointer);
    chart.addEventListener('pointerleave', onLeave);
    chart.addEventListener('keydown', onChartKey);
    chart.addEventListener('focus', onChartFocus);
    chart.addEventListener('blur', onLeave);
    resize.observe(chart);

    return () => {
        cancelAll();
        clearTimeout(closeTimer);
        resize.disconnect();
        if (isOpen) { if (dialog.open) dialog.close(); unlockScroll(); }
        root.removeEventListener('kbi-open-dashboard', onOpenEvent);
        origin.removeEventListener('click', onOriginClick);
        openButton.removeEventListener('click', onOpenButton);
        dialog.removeEventListener('click', onDialogClick);
        dialog.removeEventListener('cancel', onCancel);
        dialog.removeEventListener('close', onClose);
        chart.removeEventListener('pointermove', onPointer);
        chart.removeEventListener('pointerdown', onPointer);
        chart.removeEventListener('pointerleave', onLeave);
        chart.removeEventListener('keydown', onChartKey);
        chart.removeEventListener('focus', onChartFocus);
        chart.removeEventListener('blur', onLeave);
    };
}
