import { test } from 'node:test';
import assert from 'node:assert/strict';
import { roadState, formatPrice, COUNT_MS } from './motion.js';

test('desktop: the line fills from stop to stop as the road scrolls up the screen', () => {
    // vh 800: progress starts when the road is at 85% (680 px) and is full at 35% (280 px).
    const at = (roadTop) => roadState({ vertical: false, vh: 800, roadTop, dotTops: [], count: 4 });
    assert.deepEqual(at(700), { reached: [false, false, false, false], seg: [0, 0, 0, 0] });
    assert.deepEqual(at(680).reached, [true, false, false, false]);
    const half = at(480);   // progress 0.5 → 1.5 segments
    assert.deepEqual(half.reached, [true, true, false, false]);
    assert.deepEqual(half.seg, [1, 0.5, 0, 0]);
    assert.deepEqual(at(100), { reached: [true, true, true, true], seg: [1, 1, 1, 0] });
});
test('phones: each stop is reached when its dot passes 70% of the screen', () => {
    const state = roadState({ vertical: true, vh: 1000, roadTop: 0, dotTops: [500, 700, 900, 1100], count: 4 });
    assert.deepEqual(state.reached, [true, true, false, false]);
    assert.deepEqual(state.seg, [1, 0, 0, 0]);
    const between = roadState({ vertical: true, vh: 1000, roadTop: 0, dotTops: [300, 600, 900, 1200], count: 4 });
    assert.equal(between.seg[1], (700 - 600) / 300);
});
test('prices count up in the same format the server printed', () => {
    assert.equal(COUNT_MS, 900);
    assert.equal(formatPrice('$12.00', 6), '$6.00');
    assert.equal(formatPrice('$12.00', 0), '$0.00');
    assert.equal(formatPrice('$1,250.00', 1250), '$1,250.00');
    assert.equal(formatPrice('៛20,000', 5000), '៛5,000');
    assert.equal(formatPrice('Free', 3), 'Free');
});
