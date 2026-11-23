import { test } from 'node:test';
import assert from 'node:assert/strict';
import { PLAY_MS, nextIndex, keyTarget } from './motion.js';

test('each business type plays for 3.2 seconds', () => {
    assert.equal(PLAY_MS, 3200);
});
test('auto-play loops back to the first type', () => {
    assert.equal(nextIndex(0, 9), 1);
    assert.equal(nextIndex(8, 9), 0);
    assert.equal(nextIndex(0, 1), 0);
    assert.equal(nextIndex(0, 0), 0);
});
test('arrow keys, Home and End move between tabs and wrap around', () => {
    assert.equal(keyTarget('ArrowDown', 0, 9), 1);
    assert.equal(keyTarget('ArrowRight', 8, 9), 0);
    assert.equal(keyTarget('ArrowUp', 0, 9), 8);
    assert.equal(keyTarget('ArrowLeft', 3, 9), 2);
    assert.equal(keyTarget('Home', 5, 9), 0);
    assert.equal(keyTarget('End', 2, 9), 8);
    assert.equal(keyTarget('Enter', 2, 9), null);
    assert.equal(keyTarget('ArrowDown', 0, 0), null);
});
