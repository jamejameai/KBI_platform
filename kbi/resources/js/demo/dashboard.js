// Sample dashboard for the homepage "Try it" demo: data and chart geometry. Unit tested.
//
// The sample shop is the same one JJ answers about (App\Services\Ai\DemoBusinessData): today $187.50
// from 46 orders, yesterday $214.25 from 52, the last 7 days $1,349.00 from 331 orders with
// $512.90 cost of goods and $251.50 expenses. All amounts are cents.

const REVENUE = [
    15575, 17425, 14900, 14550, 17250, 16900, 15425, 14950, 17475, 16800,
    15100, 17250, 18125, 16475, 15725, 17675, 19500, 17275, 16225, 19325,
    19425, 17275, 18500, 17675, 19850, 18325, 20150, 18725, 21425, 18750,
];
const ORDERS = [
    39, 43, 36, 35, 43, 41, 40, 37, 45, 41,
    37, 44, 45, 41, 40, 43, 49, 43, 41, 47,
    48, 42, 46, 44, 49, 45, 50, 45, 52, 46,
];

/** One entry per day, oldest first; the last one is today. */
export const SAMPLE_DAYS = REVENUE.map((cents, i) => ({ cents, orders: ORDERS[i] }));

/** The periods the dashboard can show, with their cost of goods, expenses and top-seller quantities. */
export const RANGES = {
    '30d': { days: 30, cogs: 199760, expenses: 97700, sold: [486, 264, 231, 172] },
    '7d': { days: 7, cogs: 51290, expenses: 25150, sold: [124, 68, 59, 44] },
};

/** Menu items (ids match public/images/demo/*.webp) with their prices. */
const SELLERS = [
    { id: 'iced-milk-coffee', price: 150 },
    { id: 'num-pang', price: 250 },
    { id: 'green-milk-tea', price: 175 },
    { id: 'latte', price: 225 },
];

/** The days in a period with their revenue, orders and average order (rounded to the cent). */
export function rangeData(key) {
    const days = SAMPLE_DAYS.slice(-RANGES[key].days);
    const revenue = days.reduce((sum, d) => sum + d.cents, 0);
    const orders = days.reduce((sum, d) => sum + d.orders, 0);
    return { days, revenue, orders, average: Math.round(revenue / orders) };
}

/** Revenue → cost of goods → gross profit → expenses → net profit; profits are estimates. */
export function profitRows(key) {
    const { revenue } = rangeData(key);
    const { cogs, expenses } = RANGES[key];
    const gross = revenue - cogs;
    return [
        { key: 'revenue', cents: revenue },
        { key: 'cogs', cents: cogs },
        { key: 'gross', cents: gross, estimate: true },
        { key: 'expenses', cents: expenses },
        { key: 'net', cents: gross - expenses, estimate: true },
    ];
}

/** Best sellers in a period, highest takings first: quantity × menu price. */
export function topSellers(key) {
    return SELLERS.map((item, i) => ({ ...item, qty: RANGES[key].sold[i], cents: RANGES[key].sold[i] * item.price }))
        .sort((a, b) => b.cents - a.cents);
}

/** A friendly top for the y-axis: 1, 2, 2.5, 5 or 10 times a power of ten, at least the largest value. */
export function niceMax(value) {
    if (!(value > 0)) return 100;
    const magnitude = 10 ** Math.floor(Math.log10(value));
    return [1, 2, 2.5, 5, 10].map((step) => step * magnitude).find((top) => top >= value);
}

/** Values → points inside the chart box (y grows downwards, 0 sits on the bottom padding). */
export function chartPoints(values, { width, height, padX, padTop, padBottom, max }) {
    const n = values.length;
    const inner = height - padTop - padBottom;
    return values.map((v, i) => ({
        x: n === 1 ? width / 2 : padX + (i * (width - 2 * padX)) / (n - 1),
        y: padTop + (1 - v / max) * inner,
    }));
}

const r2 = (n) => Math.round(n * 100) / 100;

/**
 * A smooth line through every point that never overshoots (monotone cubic in x, as d3's curveMonotoneX):
 * each curve's handles stay within the heights of the two days it joins, so peaks and dips stay true.
 */
export function smoothPath(points) {
    const n = points.length;
    if (!n) return '';
    if (n === 1) return `M${r2(points[0].x)},${r2(points[0].y)}`;
    const slope = (i) => (points[i + 1].y - points[i].y) / (points[i + 1].x - points[i].x);
    const tangents = points.map((_, i) => {
        if (i === 0 || i === n - 1) return null;
        const h0 = points[i].x - points[i - 1].x, h1 = points[i + 1].x - points[i].x;
        const s0 = slope(i - 1), s1 = slope(i);
        const p = (s0 * h1 + s1 * h0) / (h0 + h1);
        return (Math.sign(s0) + Math.sign(s1)) * Math.min(Math.abs(s0), Math.abs(s1), 0.5 * Math.abs(p)) || 0;
    });
    tangents[0] = n === 2 ? slope(0) : (3 * slope(0) - tangents[1]) / 2;
    tangents[n - 1] = n === 2 ? slope(n - 2) : (3 * slope(n - 2) - tangents[n - 2]) / 2;
    let d = `M${r2(points[0].x)},${r2(points[0].y)}`;
    for (let i = 0; i < n - 1; i++) {
        const a = points[i], b = points[i + 1], h = (b.x - a.x) / 3;
        d += `C${r2(a.x + h)},${r2(a.y + h * tangents[i])} ${r2(b.x - h)},${r2(b.y - h * tangents[i + 1])} ${r2(b.x)},${r2(b.y)}`;
    }
    return d;
}

/** The smooth line closed down to the baseline, for the soft fill under it. */
export function areaPath(points, baseY) {
    if (!points.length) return '';
    return `${smoothPath(points)}L${r2(points.at(-1).x)},${r2(baseY)}L${r2(points[0].x)},${r2(baseY)}Z`;
}

/** The index of the point closest to x (hover and touch on the chart). */
export function nearestIndex(points, x) {
    let best = 0;
    points.forEach((p, i) => { if (Math.abs(p.x - x) < Math.abs(points[best].x - x)) best = i; });
    return best;
}

/** The calendar day of each of the last `count` days, ending with today. */
export function dayDates(count, today = new Date()) {
    return Array.from({ length: count }, (_, i) => new Date(today.getFullYear(), today.getMonth(), today.getDate() - (count - 1 - i)));
}

const KM_MONTHS = ['មករា', 'កុម្ភៈ', 'មីនា', 'មេសា', 'ឧសភា', 'មិថុនា', 'កក្កដា', 'សីហា', 'កញ្ញា', 'តុលា', 'វិច្ឆិកា', 'ធ្នូ'];
const KM_WEEKDAYS = ['អាទិត្យ', 'ចន្ទ', 'អង្គារ', 'ពុធ', 'ព្រហ', 'សុក្រ', 'សៅរ៍'];

/**
 * Formats a chart date for the x-axis ('axis' | 'weekday') or tooltip ('tip').
 * Khmer uses explicit short names so browsers with slim ICU bundles never mix English dates with "ថ្ងៃនេះ".
 */
export function formatChartDate(date, kind, locale = 'en-US') {
    if (String(locale).startsWith('km')) {
        const w = KM_WEEKDAYS[date.getDay()];
        const d = date.getDate();
        const m = KM_MONTHS[date.getMonth()];
        if (kind === 'weekday') return w;
        if (kind === 'axis') return `${d} ${m}`;
        return `${w} ${d} ${m}`;
    }
    const opts = kind === 'weekday'
        ? { weekday: 'short' }
        : kind === 'axis'
            ? { day: 'numeric', month: 'short' }
            : { weekday: 'short', day: 'numeric', month: 'short' };
    return new Intl.DateTimeFormat(locale, opts).format(date);
}
