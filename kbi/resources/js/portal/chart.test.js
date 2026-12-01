import test from 'node:test';
import assert from 'node:assert/strict';
import {
    formatPortalMoney,
    niceCurrencyMax,
    buildSeriesPoints,
    formatBucketLabel,
    pickAxisIndices,
    summarizeSeries,
} from './chart.js';

test('portal money formats USD and KHR cleanly in full and compact forms', () => {
    assert.equal(formatPortalMoney(124550, 'USD'), '$1,245.50');
    assert.equal(formatPortalMoney(-500, 'USD'), '−$5.00');
    assert.equal(formatPortalMoney(125000, 'USD', { compact: true }), '$1.3k');
    assert.equal(formatPortalMoney(410000, 'KHR'), '410,000៛');
    assert.equal(formatPortalMoney(1500000, 'KHR', { compact: true }), '1.5M៛');
});

test('niceCurrencyMax rounds up to clean intervals for USD and KHR', () => {
    assert.equal(niceCurrencyMax(0, 'USD'), 10000);
    assert.equal(niceCurrencyMax(18750, 'USD'), 20000);
    assert.equal(niceCurrencyMax(340000, 'KHR'), 500000);
});

test('bucket labels format hourly, daily, weekly and monthly in English and Khmer', () => {
    assert.equal(formatBucketLabel({ date: '2026-12-01', hour: 14 }, 'hourly', 'axis', 'en'), '14:00');
    assert.equal(formatBucketLabel({ date: '2026-12-01', hour: 14 }, 'hourly', 'tip', 'en'), '14:00 – 15:00');
    assert.match(formatBucketLabel({ date: '2026-12-01' }, 'daily', 'axis', 'km'), /ធ្នូ/);
    assert.match(formatBucketLabel({ date: '2026-12-01', end_date: '2026-12-07' }, 'weekly', 'tip', 'en'), /–/);
    assert.equal(formatBucketLabel({ date: '2026-12-01' }, 'monthly', 'axis', 'km'), 'ធ្នូ');
});

test('buildSeriesPoints and summarizeSeries handle single and multi-point data', () => {
    const pts = buildSeriesPoints([1000, 2000, 1500], { left: 54, width: 400, height: 200, padX: 12, padTop: 14, padBottom: 30, max: 2000 });
    assert.equal(pts.length, 3);
    assert.equal(pts[1].y, 14);
    assert.ok(pts[0].x < pts[1].x && pts[1].x < pts[2].x);

    const s = summarizeSeries([
        { date: '2026-12-01', revenue: 1000, expenses: 200, orders: 4 },
        { date: '2026-12-02', revenue: 3000, expenses: 0, orders: 9 },
    ]);
    assert.equal(s.totalRevenue, 4000);
    assert.equal(s.totalExpenses, 200);
    assert.equal(s.totalOrders, 13);
    assert.equal(s.peakIndex, 1);
    assert.equal(s.hasExpenses, true);

    assert.deepEqual(pickAxisIndices(24, 600, 'hourly'), [0, 4, 8, 12, 16, 20, 23]);
});
