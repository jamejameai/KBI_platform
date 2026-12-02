/**
 * Interactive SVG + Alpine.js analytics charts for the KBI POS Dashboard (Green Edition).
 * Strict palette: Green (#168653, #126B42, #E5F1E9, #F0F7F2), Gray (#202522, #747E78, #F3F5F4, #E5E9E6), White (#FFFFFF).
 */

function niceMax(rawMax) {
    if (!rawMax || rawMax <= 0) return 100;
    const exp = Math.floor(Math.log10(rawMax));
    const base = Math.pow(10, exp);
    const frac = rawMax / base;
    let nice = 1;
    if (frac <= 1) nice = 1;
    else if (frac <= 2) nice = 2;
    else if (frac <= 2.5) nice = 2.5;
    else if (frac <= 5) nice = 5;
    else nice = 10;
    return nice * base;
}

function formatAxisTick(value, currency, isCount = false) {
    if (isCount) {
        return `${Math.round(value)}`;
    }
    const val = currency === 'KHR' ? value : value / 100;
    const sym = currency === 'KHR' ? '៛' : '$';
    const abs = Math.abs(val);
    let num;
    if (abs >= 1_000_000) num = `${(val / 1_000_000).toFixed(1).replace(/\.0$/, '')}M`;
    else if (abs >= 1_000) num = `${(val / 1_000).toFixed(1).replace(/\.0$/, '')}k`;
    else if (currency === 'KHR') num = `${Math.round(val)}`;
    else num = Number.isInteger(val) ? `${val}` : val.toFixed(2);
    return currency === 'KHR' ? `${num}${sym}` : `${sym}${num}`;
}

function smoothLinePath(points) {
    if (!points.length) return '';
    if (points.length === 1) return `M ${points[0].x.toFixed(2)} ${points[0].y.toFixed(2)}`;
    let d = `M ${points[0].x.toFixed(2)} ${points[0].y.toFixed(2)}`;
    for (let i = 0; i < points.length - 1; i++) {
        const p0 = points[Math.max(0, i - 1)];
        const p1 = points[i];
        const p2 = points[i + 1];
        const p3 = points[Math.min(points.length - 1, i + 2)];
        const cp1x = p1.x + (p2.x - p0.x) / 6;
        const cp1y = p1.y + (p2.y - p0.y) / 6;
        const cp2x = p2.x - (p3.x - p1.x) / 6;
        const cp2y = p2.y - (p3.y - p1.y) / 6;
        d += ` C ${cp1x.toFixed(2)} ${cp1y.toFixed(2)}, ${cp2x.toFixed(2)} ${cp2y.toFixed(2)}, ${p2.x.toFixed(2)} ${p2.y.toFixed(2)}`;
    }
    return d;
}

function smoothAreaPath(points, baselineY) {
    if (!points.length) return '';
    const line = smoothLinePath(points);
    const last = points[points.length - 1];
    const first = points[0];
    return `${line} L ${last.x.toFixed(2)} ${baselineY.toFixed(2)} L ${first.x.toFixed(2)} ${baselineY.toFixed(2)} Z`;
}

document.addEventListener('alpine:init', () => {
    const Alpine = window.Alpine;

    /**
     * Revenue Overview — interactive smooth line/area chart supporting
     * metric modes: 'all' (Revenue + Expenses), 'revenue', 'expenses', 'orders'.
     */
    Alpine.data('kbiLineChart', (series = [], currency = 'USD', metric = 'all') => ({
        series,
        currency,
        metric,
        hover: null,
        vw: 720,
        vh: 278,
        pad: { top: 20, right: 16, bottom: 32, left: 56 },

        get isCount() {
            return this.metric === 'orders';
        },
        get showRevenue() {
            return this.metric === 'all' || this.metric === 'revenue';
        },
        get showExpenses() {
            return this.metric === 'all' || this.metric === 'expenses';
        },
        get showOrders() {
            return this.metric === 'orders';
        },
        get hasData() {
            if (this.metric === 'orders') return this.series.some((d) => (d.orders || 0) > 0);
            if (this.metric === 'revenue') return this.series.some((d) => (d.revenue || 0) > 0);
            if (this.metric === 'expenses') return this.series.some((d) => (d.expenses || 0) > 0);
            return this.series.some((d) => (d.revenue || 0) > 0 || (d.expenses || 0) > 0);
        },
        get plotW() {
            return this.vw - this.pad.left - this.pad.right;
        },
        get plotH() {
            return this.vh - this.pad.top - this.pad.bottom;
        },
        get maxVal() {
            let raw = 0;
            for (const d of this.series) {
                if (this.showOrders) raw = Math.max(raw, d.orders || 0);
                else {
                    if (this.showRevenue) raw = Math.max(raw, d.revenue || 0);
                    if (this.showExpenses) raw = Math.max(raw, d.expenses || 0);
                }
            }
            return this.isCount ? Math.max(4, niceMax(raw)) : niceMax(raw);
        },
        get yTicks() {
            const m = this.maxVal;
            return [0, 0.25, 0.5, 0.75, 1].map((frac) => ({
                y: this.pad.top + this.plotH * (1 - frac),
                label: formatAxisTick(m * frac, this.currency, this.isCount),
            }));
        },
        xAt(i) {
            const n = this.series.length;
            if (n <= 1) return this.pad.left + this.plotW / 2;
            return this.pad.left + (i / (n - 1)) * this.plotW;
        },
        yAt(val) {
            const clamped = Math.max(0, Math.min(this.maxVal, val || 0));
            return this.pad.top + this.plotH * (1 - clamped / this.maxVal);
        },
        get revPoints() {
            return this.series.map((d, i) => ({ x: this.xAt(i), y: this.yAt(d.revenue) }));
        },
        get expPoints() {
            return this.series.map((d, i) => ({ x: this.xAt(i), y: this.yAt(d.expenses) }));
        },
        get orderPoints() {
            return this.series.map((d, i) => ({ x: this.xAt(i), y: this.yAt(d.orders) }));
        },
        get revPath() { return smoothLinePath(this.revPoints); },
        get revArea() { return smoothAreaPath(this.revPoints, this.pad.top + this.plotH); },
        get expPath() { return smoothLinePath(this.expPoints); },
        get expArea() { return smoothAreaPath(this.expPoints, this.pad.top + this.plotH); },
        get orderPath() { return smoothLinePath(this.orderPoints); },
        get orderArea() { return smoothAreaPath(this.orderPoints, this.pad.top + this.plotH); },
        get labelStep() {
            const n = this.series.length;
            return n <= 8 ? 1 : Math.ceil(n / 7);
        },
        shouldShowLabel(i) {
            return i === 0 || i === this.series.length - 1 || i % this.labelStep === 0;
        },
        onPointerMove(evt) {
            if (!this.series.length) return;
            const rect = evt.currentTarget.getBoundingClientRect();
            const relX = ((evt.clientX - rect.left) / rect.width) * this.vw;
            const t = (relX - this.pad.left) / Math.max(1, this.plotW);
            const idx = Math.round(t * (this.series.length - 1));
            this.hover = Math.max(0, Math.min(this.series.length - 1, idx));
        },
        get active() {
            return this.hover !== null ? this.series[this.hover] : null;
        },
        get tooltipLeftPct() {
            if (this.hover === null) return 50;
            const pct = (this.xAt(this.hover) / this.vw) * 100;
            return Math.max(15, Math.min(85, pct));
        },
    }));

    /**
     * Sales by Category — interactive SVG donut chart (Green & Gray palette only).
     */
    Alpine.data('kbiDonutChart', (items = [], totalFmt = '$0.00') => ({
        items,
        totalFmt,
        hover: null,
        radius: 68,
        strokeWidth: 22,

        get circumference() {
            return 2 * Math.PI * this.radius;
        },
        get segments() {
            const total = this.items.reduce((acc, it) => acc + (it.revenue || 0), 0);
            if (total <= 0) return [];
            const gap = this.items.length > 1 ? 3 : 0;
            let offset = 0;
            return this.items.map((it, idx) => {
                const frac = (it.revenue || 0) / total;
                const len = Math.max(0, frac * this.circumference - gap);
                const seg = {
                    ...it,
                    idx,
                    dashArray: `${len.toFixed(2)} ${(this.circumference - len).toFixed(2)}`,
                    dashOffset: (-offset).toFixed(2),
                };
                offset += frac * this.circumference;
                return seg;
            });
        },
        get activeItem() {
            return this.hover !== null ? this.items[this.hover] : null;
        },
    }));
});
