import { test } from 'node:test';
import assert from 'node:assert/strict';
import { formatMoney, parseAmount } from './money.js';
import { ledgerTotals, validateEntry, MAX_DESC } from './ledger.js';
import { addItem, removeItem, cartSummary, MAX_QTY } from './cart.js';
import {
    SAMPLE_DAYS, RANGES, rangeData, profitRows, topSellers,
    chartPoints, smoothPath, areaPath, niceMax, nearestIndex, dayDates, formatChartDate,
} from './dashboard.js';

test('money is shown as dollars with grouping, a true minus sign and an optional plus', () => {
    assert.equal(formatMoney(524025), '$5,240.25');
    assert.equal(formatMoney(0), '$0.00');
    assert.equal(formatMoney(-199760), '−$1,997.60');
    assert.equal(formatMoney(1250, { sign: true }), '+$12.50');
    assert.equal(formatMoney(-1250, { sign: true }), '−$12.50');
});
test('amounts typed by a visitor become cents, or null when not a usable amount', () => {
    assert.equal(parseAmount('12'), 1200);
    assert.equal(parseAmount(' $1,250.5 '), 125050);
    assert.equal(parseAmount('0.005'), 1);
    assert.equal(parseAmount('0'), null);
    assert.equal(parseAmount('-5'), null);
    assert.equal(parseAmount('abc'), null);
    assert.equal(parseAmount(''), null);
    assert.equal(parseAmount('1000000.01'), null);
});

test('ledger totals money in, money out and the difference', () => {
    const rows = [{ kind: 'sale', cents: 12550 }, { kind: 'expense', cents: 1800 }, { kind: 'sale', cents: 6200 }, { kind: 'expense', cents: 600 }];
    assert.deepEqual(ledgerTotals(rows), { inCents: 18750, outCents: 2400, diffCents: 16350 });
    assert.deepEqual(ledgerTotals([{ kind: 'expense', cents: 500 }]), { inCents: 0, outCents: 500, diffCents: -500 });
});
test('a ledger entry needs a short description and an amount above zero', () => {
    assert.deepEqual(validateEntry({ desc: '  Ice  ', amount: '3.5' }), { ok: true, error: null, desc: 'Ice', cents: 350 });
    assert.equal(validateEntry({ desc: ' ', amount: '3' }).error, 'desc');
    assert.equal(validateEntry({ desc: 'Ice', amount: '0' }).error, 'amount');
    assert.equal(validateEntry({ desc: 'x'.repeat(MAX_DESC + 1), amount: '3' }).error, 'desc');
});

test('the menu cart adds and removes items and never goes below zero or above the limit', () => {
    let cart = {};
    cart = addItem(cart, 'latte');
    cart = addItem(cart, 'latte');
    cart = addItem(cart, 'num-pang');
    assert.deepEqual(cart, { latte: 2, 'num-pang': 1 });
    cart = removeItem(removeItem(cart, 'num-pang'), 'num-pang');
    assert.deepEqual(cart, { latte: 2 });
    let full = {};
    for (let i = 0; i < MAX_QTY + 5; i++) full = addItem(full, 'latte');
    assert.equal(full.latte, MAX_QTY);
    const items = [{ id: 'latte', cents: 225 }, { id: 'num-pang', cents: 250 }];
    assert.deepEqual(cartSummary({ latte: 2, 'num-pang': 1 }, items), { count: 3, totalCents: 700 });
    assert.deepEqual(cartSummary({}, items), { count: 0, totalCents: 0 });
});

test('the sample month matches what JJ says about the same shop', () => {
    assert.equal(SAMPLE_DAYS.length, 30);
    assert.deepEqual(SAMPLE_DAYS.at(-1), { cents: 18750, orders: 46 });   // today
    assert.deepEqual(SAMPLE_DAYS.at(-2), { cents: 21425, orders: 52 });   // yesterday
    const week = rangeData('7d');
    assert.equal(week.days.length, 7);
    assert.equal(week.revenue, 134900);
    assert.equal(week.orders, 331);
    assert.equal(week.average, 408);   // $1,349.00 / 331 = $4.0755 → $4.08
    const month = rangeData('30d');
    assert.equal(month.revenue, 524025);
    assert.equal(month.orders, 1297);
    assert.deepEqual(Object.keys(RANGES), ['30d', '7d']);
});
test('profit rows add up: revenue − cost of goods = gross, gross − expenses = net (both estimates)', () => {
    for (const key of Object.keys(RANGES)) {
        const rows = Object.fromEntries(profitRows(key).map((r) => [r.key, r.cents]));
        assert.equal(rows.gross, rows.revenue - rows.cogs);
        assert.equal(rows.net, rows.gross - rows.expenses);
    }
    assert.deepEqual(profitRows('7d').map((r) => r.cents), [134900, 51290, 83610, 25150, 58460]);
    assert.deepEqual(profitRows('30d').map((r) => r.cents), [524025, 199760, 324265, 97700, 226565]);   // the preview card shows $5,240.25 and $2,265.65
    assert.deepEqual(profitRows('7d').filter((r) => r.estimate).map((r) => r.key), ['gross', 'net']);
});
test('top sellers are quantity × menu price and never exceed revenue', () => {
    for (const key of Object.keys(RANGES)) {
        const sellers = topSellers(key);
        sellers.forEach((s) => assert.equal(s.cents, s.qty * s.price));
        assert.ok(sellers.reduce((sum, s) => sum + s.cents, 0) < rangeData(key).revenue);
        assert.deepEqual(sellers.map((s) => s.cents), [...sellers.map((s) => s.cents)].sort((a, b) => b - a));
    }
});

test('the chart scale rounds the top up to a friendly number', () => {
    assert.equal(niceMax(21425), 25000);
    assert.equal(niceMax(9000), 10000);
    assert.equal(niceMax(0), 100);
});
test('points spread across the width and sit inside the padding', () => {
    const pts = chartPoints([0, 50, 100], { width: 300, height: 120, padX: 10, padTop: 10, padBottom: 10, max: 100 });
    assert.deepEqual(pts, [{ x: 10, y: 110 }, { x: 150, y: 60 }, { x: 290, y: 10 }]);
    assert.deepEqual(chartPoints([40], { width: 300, height: 120, padX: 10, padTop: 10, padBottom: 10, max: 100 }), [{ x: 150, y: 70 }]);
});
test('the line is a smooth curve through every point that never overshoots its neighbours', () => {
    const pts = [{ x: 0, y: 100 }, { x: 10, y: 20 }, { x: 20, y: 20 }, { x: 30, y: 90 }, { x: 40, y: 10 }];
    const d = smoothPath(pts);
    assert.ok(d.startsWith('M0,100'));
    assert.equal((d.match(/C/g) ?? []).length, pts.length - 1);
    // every control point's y stays within the y-range of the segment it shapes
    const nums = d.replace(/^M[^C]*/, '').split('C').filter(Boolean).map((seg) => seg.trim().split(/[ ,]+/).map(Number));
    nums.forEach((n, i) => {
        const lo = Math.min(pts[i].y, pts[i + 1].y), hi = Math.max(pts[i].y, pts[i + 1].y);
        for (const y of [n[1], n[3]]) assert.ok(y >= lo - 1e-9 && y <= hi + 1e-9, `segment ${i} control y ${y} outside ${lo}..${hi}`);
        assert.deepEqual([n[4], n[5]], [pts[i + 1].x, pts[i + 1].y]);
    });
    assert.equal(smoothPath([{ x: 5, y: 5 }]), 'M5,5');
    assert.ok(areaPath(pts, 120).endsWith('L40,120L0,120Z'));
});
test('hovering picks the nearest day', () => {
    const pts = [{ x: 0 }, { x: 10 }, { x: 20 }];
    assert.equal(nearestIndex(pts, -5), 0);
    assert.equal(nearestIndex(pts, 14), 1);
    assert.equal(nearestIndex(pts, 16), 2);
    assert.equal(nearestIndex(pts, 99), 2);
});
test('each day gets its real date counting back from today', () => {
    const dates = dayDates(3, new Date(2026, 10, 23, 15, 30));
    assert.deepEqual(dates.map((d) => [d.getMonth(), d.getDate()]), [[10, 21], [10, 22], [10, 23]]);
});
test('chart dates always render in Khmer when the locale is Khmer and English otherwise', () => {
    const sun = new Date(2026, 10, 22);
    assert.equal(formatChartDate(sun, 'weekday', 'km-KH'), 'អាទិត្យ');
    assert.equal(formatChartDate(sun, 'axis', 'km-KH'), '22 វិច្ឆិកា');
    assert.equal(formatChartDate(sun, 'tip', 'km-KH'), 'អាទិត្យ 22 វិច្ឆិកា');
    assert.equal(formatChartDate(sun, 'weekday', 'en-US'), 'Sun');
    assert.match(formatChartDate(sun, 'axis', 'en-US'), /Nov 22|22 Nov/);
});
