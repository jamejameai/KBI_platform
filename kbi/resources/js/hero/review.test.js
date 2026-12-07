import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { focusCenterFor } from './camera.js';
import { BREAK_ORDER, REVIEW_TIMING, pickVideoTier } from './review.js';

const scene = JSON.parse(readFileSync(new URL('./hero-shop.json', import.meta.url)));

test('focusCenterFor centres the 3D shophouse cleanly on desktop and mobile', () => {
    const desktop = focusCenterFor({ width: 1440, height: 900, viewHeight: 900, house: { x: 460, y: 90, w: 860 }, frame: scene.frame });
    const h = (860 * scene.frame.h) / scene.frame.w;
    assert.ok(desktop.scale > 1 && desktop.scale <= 1.08);
    const centerX = 460 + desktop.x + (860 * desktop.scale) / 2;
    const centerY = 90 + desktop.y + (h * desktop.scale) / 2;
    assert.ok(Math.abs(centerX - 720) < 1, `centerX=${centerX}`);
    assert.ok(Math.abs(centerY - 468) < 1, `centerY=${centerY}`);

    const mobile = focusCenterFor({ width: 390, height: 844, viewHeight: 844, house: { x: -12, y: 420, w: 440 }, frame: scene.frame });
    assert.ok(mobile.scale > 1 && mobile.scale <= 1.05);
});

test('disassembly peels all 7 architectural layers top-to-bottom and timing stays brisk', () => {
    assert.deepEqual(BREAK_ORDER, ['ai', 'roof', 'second', 'first', 'ground', 'street', 'base']);
    assert.ok(REVIEW_TIMING.REVEAL_AT_MS >= 600 && REVIEW_TIMING.REVEAL_AT_MS <= 1000);
    assert.ok(REVIEW_TIMING.REASSEMBLE_MS >= 500 && REVIEW_TIMING.REASSEMBLE_MS <= 1000);
});

test('video tier selection picks 720p on narrow screens and 1080p on wide screens', () => {
    assert.equal(pickVideoTier(390), '720');
    assert.equal(pickVideoTier(1440), '1080');
});
