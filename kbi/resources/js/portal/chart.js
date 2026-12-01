/*
 * Owner portal rounded line analyst chart: smooth monotone cubic curves,
 * USD/KHR formatting, EN/KM bucket labels, and interactive crosshair/tooltip.
 */
import { smoothPath, areaPath, nearestIndex } from '../demo/dashboard.js';

const SVG_NS = 'http://www.w3.org/2000/svg';
const KM_MONTHS = ['មករា', 'កុម្ភៈ', 'មីនា', 'មេសា', 'ឧសភា', 'មិថុនា', 'កក្កដា', 'សីហា', 'កញ្ញា', 'តុលា', 'វិច្ឆិកា', 'ធ្នូ'];
const KM_WEEKDAYS = ['អាទិត្យ', 'ចន្ទ', 'អង្គារ', 'ពុធ', 'ព្រហ', 'សុក្រ', 'សៅរ៍'];
const prefersReducedMotion = () => typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

const CURRENCIES = {
    USD: { decimals: 2, symbol: '$', symbolAfter: false },
    KHR: { decimals: 0, symbol: '៛', symbolAfter: true },
};

const numInt = new Intl.NumberFormat('en-US', { maximumFractionDigits: 0 });
const numDec = new Intl.NumberFormat('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 });

/** Formats integer minor units into USD ($1,234.50) or KHR (410,000៛), optionally compact for axes. */
export function formatPortalMoney(minor, currency = 'USD', { compact = false } = {}) {
    const spec = CURRENCIES[currency] ?? CURRENCIES.USD;
    const raw = Number(minor) || 0;
    const neg = raw < 0;
    const major = Math.abs(raw) / (10 ** spec.decimals);

    let body;
    if (compact) {
        if (major >= 1_000_000) {
            body = `${trimZero((major / 1_000_000).toFixed(1))}M`;
        } else if (major >= 1_000) {
            body = `${trimZero((major / 1_000).toFixed(major >= 10_000 ? 0 : 1))}k`;
        } else if (spec.decimals > 0 && major > 0 && major < 10 && !Number.isInteger(major)) {
            body = trimZero(major.toFixed(2));
        } else {
            body = numInt.format(Math.round(major));
        }
    } else if (spec.decimals === 0) {
        body = numInt.format(Math.round(major));
    } else {
        body = numDec.format(major);
    }

    const formatted = spec.symbolAfter ? `${body}${spec.symbol}` : `${spec.symbol}${body}`;
    return neg ? `−${formatted}` : formatted;
}

function trimZero(str) {
    return str.replace(/\.0+$/, '').replace(/(\.\d*[1-9])0+$/, '$1');
}

/** Friendly y-axis top in minor units so gridlines always land on clean round numbers. */
export function niceCurrencyMax(minorValue, currency = 'USD') {
    const spec = CURRENCIES[currency] ?? CURRENCIES.USD;
    const scale = 10 ** spec.decimals;
    const major = Math.max(0, Number(minorValue) || 0) / scale;
    if (!(major > 0)) {
        return (currency === 'KHR' ? 100_000 : 100) * scale;
    }
    const mag = 10 ** Math.floor(Math.log10(major));
    const niceMajor = [1, 2, 2.5, 5, 10].map((s) => s * mag).find((top) => top >= major) ?? major;
    return Math.round(niceMajor * scale);
}

/** Computes canvas coordinates for each series point. */
export function buildSeriesPoints(values, { left, width, height, padX, padTop, padBottom, max }) {
    const n = values.length;
    const plotW = Math.max(1, width - left);
    const innerH = Math.max(1, height - padTop - padBottom);
    const safeMax = Math.max(1, max);

    return values.map((v, i) => ({
        x: left + (n <= 1 ? plotW / 2 : padX + (i * (plotW - 2 * padX)) / (n - 1)),
        y: padTop + (1 - Math.max(0, Number(v) || 0) / safeMax) * innerH,
    }));
}

/** Parses YYYY-MM-DD in local calendar components (no UTC day-shift bugs). */
function parseIsoDate(iso) {
    const [y, m, d] = String(iso || '2026-01-01').split('-').map(Number);
    return new Date(y || 2026, (m || 1) - 1, d || 1);
}

/** Formats a bucket point for x-axis ticks ('axis') or hover tooltips ('tip') in EN or KM. */
export function formatBucketLabel(point, granularity, kind = 'axis', locale = 'en') {
    const isKm = String(locale).startsWith('km');

    if (granularity === 'hourly') {
        const h = Number(point.hour ?? 0);
        const start = `${String(h).padStart(2, '0')}:00`;
        if (kind === 'axis') return start;
        const end = `${String((h + 1) % 24).padStart(2, '0')}:00`;
        return `${start} – ${end}`;
    }

    const d = parseIsoDate(point.date);

    if (granularity === 'monthly') {
        if (isKm) {
            const m = KM_MONTHS[d.getMonth()];
            return kind === 'tip' ? `${m} ${d.getFullYear()}` : m;
        }
        return new Intl.DateTimeFormat('en-US', kind === 'tip' ? { month: 'short', year: 'numeric' } : { month: 'short' }).format(d);
    }

    if (granularity === 'weekly') {
        const startText = formatDayMonth(d, isKm);
        if (kind === 'axis' || !point.end_date || point.end_date === point.date) return startText;
        return `${startText} – ${formatDayMonth(parseIsoDate(point.end_date), isKm)}`;
    }

    // daily
    if (kind === 'weekday') {
        return isKm ? KM_WEEKDAYS[d.getDay()] : new Intl.DateTimeFormat('en-US', { weekday: 'short' }).format(d);
    }
    if (kind === 'axis') {
        return formatDayMonth(d, isKm);
    }
    if (isKm) {
        return `${KM_WEEKDAYS[d.getDay()]} ${formatDayMonth(d, true)}`;
    }
    return new Intl.DateTimeFormat('en-US', { weekday: 'short', day: 'numeric', month: 'short' }).format(d);
}

function formatDayMonth(date, isKm) {
    if (isKm) return `${date.getDate()} ${KM_MONTHS[date.getMonth()]}`;
    return new Intl.DateTimeFormat('en-US', { day: 'numeric', month: 'short' }).format(date);
}

/** Picks readable, non-overlapping x-axis tick indices. */
export function pickAxisIndices(count, width, granularity) {
    if (count <= 0) return [];
    if (count === 1) return [0];
    if (granularity === 'hourly') {
        return width < 440 ? [0, 6, 12, 18, 23] : [0, 4, 8, 12, 16, 20, 23].filter((i) => i < count);
    }
    if (count <= 7) return [...Array(count).keys()];
    if (granularity === 'monthly' && count <= 12) {
        return width < 480 ? [0, 3, 6, 9, count - 1].filter((i, idx, a) => i < count && a.indexOf(i) === idx) : [...Array(count).keys()];
    }
    const stops = width < 480 ? 3 : 5;
    const out = [];
    for (let k = 0; k < stops; k++) {
        const idx = Math.round((k * (count - 1)) / (stops - 1));
        if (!out.includes(idx)) out.push(idx);
    }
    return out;
}

/** Computes analyst summary stats (total, average, peak, hasData) from chart points. */
export function summarizeSeries(points) {
    if (!Array.isArray(points) || !points.length) {
        return { totalRevenue: 0, totalExpenses: 0, totalOrders: 0, avgRevenue: 0, peakIndex: -1, hasData: false, hasExpenses: false };
    }
    let totalRevenue = 0;
    let totalExpenses = 0;
    let totalOrders = 0;
    let peakIndex = 0;
    let hasExpenses = false;

    points.forEach((p, i) => {
        const rev = Number(p.revenue) || 0;
        const exp = Number(p.expenses) || 0;
        const ord = Number(p.orders) || 0;
        totalRevenue += rev;
        totalExpenses += exp;
        totalOrders += ord;
        if (exp > 0) hasExpenses = true;
        if (rev > (Number(points[peakIndex]?.revenue) || 0)) peakIndex = i;
    });

    const hasData = totalRevenue > 0 || totalExpenses > 0;
    const avgRevenue = Math.round(totalRevenue / points.length);
    return { totalRevenue, totalExpenses, totalOrders, avgRevenue, peakIndex: hasData ? peakIndex : -1, hasData, hasExpenses };
}

function svgEl(name, attrs, text) {
    const node = document.createElementNS(SVG_NS, name);
    for (const [k, v] of Object.entries(attrs)) {
        if (v !== '' && v !== null && v !== undefined) node.setAttribute(k, String(v));
    }
    if (text !== undefined) node.textContent = text;
    return node;
}

if (typeof document !== 'undefined') {
    document.addEventListener('alpine:init', () => {
        const Alpine = window.Alpine;
        if (!Alpine) return;

        Alpine.data('kbiPortalChart', () => ({
            showExpenses: true,
            _geo: null,
            _shown: null,
            _payload: null,
            _ro: null,
            _cleanup: null,

            init() {
                this._payload = this._readPayload();
                const hasExpenses = (this._payload.points || []).some((p) => Number(p.expenses) > 0);
                this.showExpenses = this._payload.granularity !== 'hourly' && hasExpenses;

                const box = this.$refs.box;
                if (!box) return;

                const onPointer = (e) => {
                    if (!this._geo) return;
                    const x = e.clientX - box.getBoundingClientRect().left;
                    this.showPoint(nearestIndex(this._geo.revPoints, x));
                };
                const onLeave = () => this.hidePoint();
                const onKey = (e) => {
                    if (!this._geo) return;
                    const last = this._geo.revPoints.length - 1;
                    const now = this._shown ?? last;
                    const map = {
                        ArrowLeft: Math.max(0, now - 1),
                        ArrowRight: Math.min(last, now + 1),
                        Home: 0,
                        End: last,
                    };
                    if (e.key === 'Escape') {
                        this.hidePoint();
                        return;
                    }
                    if (map[e.key] === undefined) return;
                    e.preventDefault();
                    this.showPoint(map[e.key]);
                };
                const onFocus = () => {
                    if (this._geo && this._shown === null) {
                        this.showPoint(this._geo.revPoints.length - 1);
                    }
                };

                box.addEventListener('pointermove', onPointer);
                box.addEventListener('pointerdown', onPointer);
                box.addEventListener('pointerleave', onLeave);
                box.addEventListener('keydown', onKey);
                box.addEventListener('focus', onFocus);
                box.addEventListener('blur', onLeave);

                this._ro = new ResizeObserver(() => this.layout({ animate: false }));
                this._ro.observe(box);

                this.$watch('showExpenses', () => this.layout({ animate: false }));

                requestAnimationFrame(() => this.layout({ animate: !prefersReducedMotion() }));

                this._cleanup = () => {
                    this._ro?.disconnect();
                    box.removeEventListener('pointermove', onPointer);
                    box.removeEventListener('pointerdown', onPointer);
                    box.removeEventListener('pointerleave', onLeave);
                    box.removeEventListener('keydown', onKey);
                    box.removeEventListener('focus', onFocus);
                    box.removeEventListener('blur', onLeave);
                };
            },

            destroy() {
                this._cleanup?.();
            },

            toggleExpenses() {
                this.showExpenses = !this.showExpenses;
            },

            _readPayload() {
                try {
                    return JSON.parse(this.$el.dataset.chart || '{}');
                } catch {
                    return { granularity: 'daily', currency: 'USD', locale: 'en', points: [], labels: {} };
                }
            },

            layout({ animate = false } = {}) {
                const box = this.$refs.box;
                const svg = this.$refs.svg;
                if (!box || !svg || !this._payload?.points?.length) return;

                const w = Math.round(box.clientWidth);
                const h = Math.round(box.clientHeight);
                if (!w || !h) return;

                const { granularity, currency, locale, points } = this._payload;
                const showExp = this.showExpenses && granularity !== 'hourly';
                const revVals = points.map((p) => Number(p.revenue) || 0);
                const expVals = points.map((p) => Number(p.expenses) || 0);
                const peakVal = Math.max(...revVals, ...(showExp ? expVals : [0]));
                const max = niceCurrencyMax(peakVal, currency);

                const left = currency === 'KHR' ? 62 : 54;
                const padTop = 14;
                const padBottom = 30;
                const padX = 12;
                const baseY = h - padBottom;

                const revPoints = buildSeriesPoints(revVals, { left, width: w, height: h, padX, padTop, padBottom, max });
                const expPoints = buildSeriesPoints(expVals, { left, width: w, height: h, padX, padTop, padBottom, max });

                this._geo = { w, h, left, padTop, baseY, revPoints, expPoints, points, granularity, currency, locale, showExp };

                svg.setAttribute('viewBox', `0 0 ${w} ${h}`);
                svg.setAttribute('width', String(w));
                svg.setAttribute('height', String(h));

                // Horizontal grid + Y labels (4 clean steps)
                const grid = this.$refs.grid;
                grid.replaceChildren();
                const steps = 4;
                for (let k = 0; k <= steps; k++) {
                    const val = Math.round((max * k) / steps);
                    const y = padTop + (1 - val / max) * (h - padTop - padBottom);
                    grid.append(svgEl('line', { x1: left, x2: w - 6, y1: y, y2: y, class: k === 0 ? 'is-base' : '' }));
                    grid.append(svgEl('text', { x: left - 10, y, class: 'pchart-y' }, formatPortalMoney(val, currency, { compact: true })));
                }

                // X-axis labels
                const picks = pickAxisIndices(points.length, w - left, granularity);
                const axisKind = granularity === 'daily' && points.length <= 7 ? 'weekday' : 'axis';
                picks.forEach((idx, j) => {
                    const anchor = picks.length > 1 && j === 0 && points.length > 7 ? 'start'
                        : picks.length > 1 && idx === points.length - 1 && points.length > 7 ? 'end'
                        : 'middle';
                    const text = formatBucketLabel(points[idx], granularity, axisKind, locale);
                    grid.append(svgEl('text', { x: revPoints[idx].x, y: h - 8, 'text-anchor': anchor }, text));
                });

                const revLine = this.$refs.revLine;
                const revArea = this.$refs.revArea;
                const expLine = this.$refs.expLine;
                const dot = this.$refs.dot;
                const expDot = this.$refs.expDot;

                revLine.setAttribute('d', smoothPath(revPoints));
                revArea.setAttribute('d', areaPath(revPoints, baseY));

                if (showExp) {
                    expLine.setAttribute('d', smoothPath(expPoints));
                    expLine.style.display = '';
                } else {
                    expLine.setAttribute('d', '');
                    expLine.style.display = 'none';
                }

                // Rest dot at last active point (or final point)
                let restIdx = points.length - 1;
                for (let i = points.length - 1; i >= 0; i--) {
                    if (revVals[i] > 0) {
                        restIdx = i;
                        break;
                    }
                }
                dot.setAttribute('cx', revPoints[restIdx].x);
                dot.setAttribute('cy', revPoints[restIdx].y);
                expDot.setAttribute('cx', expPoints[restIdx].x);
                expDot.setAttribute('cy', expPoints[restIdx].y);

                if (this._shown !== null) {
                    this.showPoint(Math.min(this._shown, points.length - 1));
                }

                if (animate && typeof revLine.getTotalLength === 'function') {
                    const len = revLine.getTotalLength();
                    if (len > 0) {
                        revLine.style.transition = 'none';
                        revLine.style.strokeDasharray = `${len} ${len}`;
                        revLine.style.strokeDashoffset = String(len);
                        revArea.style.transition = 'none';
                        revArea.style.opacity = '0';
                        void revLine.getBoundingClientRect();
                        revLine.style.transition = 'stroke-dashoffset 680ms cubic-bezier(0.2, 0.8, 0.2, 1)';
                        revLine.style.strokeDashoffset = '0';
                        revArea.style.transition = 'opacity 420ms ease 180ms';
                        revArea.style.opacity = '1';
                        setTimeout(() => {
                            revLine.style.transition = 'none';
                            revLine.style.strokeDasharray = '';
                            revLine.style.strokeDashoffset = '';
                            box.classList.add('is-ready');
                        }, 700);
                        return;
                    }
                }

                revLine.style.transition = 'none';
                revLine.style.strokeDasharray = '';
                revLine.style.strokeDashoffset = '';
                revArea.style.transition = 'none';
                revArea.style.opacity = '1';
                box.classList.add('is-ready');
            },

            showPoint(index) {
                if (!this._geo) return;
                this._shown = index;
                const { w, padTop, baseY, revPoints, expPoints, points, granularity, currency, locale, showExp } = this._geo;
                const p = revPoints[index];
                const ep = expPoints[index];
                const item = points[index];
                const labels = this._payload.labels || {};

                this.$refs.guide.setAttribute('x1', p.x);
                this.$refs.guide.setAttribute('x2', p.x);
                this.$refs.guide.setAttribute('y1', padTop);
                this.$refs.guide.setAttribute('y2', baseY);

                this.$refs.dot.setAttribute('cx', p.x);
                this.$refs.dot.setAttribute('cy', p.y);
                this.$refs.expDot.setAttribute('cx', ep.x);
                this.$refs.expDot.setAttribute('cy', ep.y);
                this.$refs.expDot.classList.toggle('is-visible', showExp && (Number(item.expenses) || 0) > 0);

                this.$refs.tipDate.textContent = formatBucketLabel(item, granularity, 'tip', locale);
                this.$refs.tipRevenue.textContent = formatPortalMoney(item.revenue, currency);

                const orderWord = Number(item.orders) === 1 ? (labels.order || 'order') : (labels.orders || 'orders');
                this.$refs.tipOrders.textContent = `${numInt.format(Number(item.orders) || 0)} ${orderWord}`;

                if (showExp) {
                    this.$refs.tipExpenseRow.hidden = false;
                    this.$refs.tipExpense.textContent = formatPortalMoney(item.expenses, currency);
                } else {
                    this.$refs.tipExpenseRow.hidden = true;
                }

                const tip = this.$refs.tip;
                tip.hidden = false;
                tip.classList.toggle('is-below', p.y < tip.offsetHeight + 22);
                const half = tip.offsetWidth / 2;
                tip.style.left = `${Math.min(w - half - 4, Math.max(half + 4, p.x))}px`;
                tip.style.top = `${p.y}px`;
                this.$refs.box.classList.add('is-pointing');
            },

            hidePoint() {
                this._shown = null;
                if (this.$refs.tip) this.$refs.tip.hidden = true;
                if (this.$refs.box) this.$refs.box.classList.remove('is-pointing');
                if (this.$refs.expDot) this.$refs.expDot.classList.remove('is-visible');
                if (this._geo) {
                    const { revPoints, points } = this._geo;
                    let restIdx = points.length - 1;
                    for (let i = points.length - 1; i >= 0; i--) {
                        if ((Number(points[i].revenue) || 0) > 0) {
                            restIdx = i;
                            break;
                        }
                    }
                    this.$refs.dot.setAttribute('cx', revPoints[restIdx].x);
                    this.$refs.dot.setAttribute('cy', revPoints[restIdx].y);
                }
            },
        }));
    });
}
