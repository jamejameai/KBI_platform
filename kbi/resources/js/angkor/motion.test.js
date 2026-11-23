import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as m from './motion.js';

const near = (a, b, eps = 1e-6) => assert.ok(Math.abs(a - b) < eps, `${a} ≈ ${b}`);

test('build front rises 13.5 → 71 m with a sine ease', () => {
    near(m.buildFront(0), 13.5); near(m.buildFront(0.15), 13.5);
    near(m.buildFront(0.15 + 4.7 / 2), 42.25); near(m.buildFront(4.85), 71); near(m.buildFront(99), 71);
});
test('sunrise runs 0 → 1 between 0.8 s and 5.4 s', () => {
    near(m.sunrise(0.8), 0); near(m.sunrise(3.1), 0.5); near(m.sunrise(5.4), 1);
});
test('camera ends exactly on the hero shot and starts further back and higher', () => {
    const end = m.heroPose(m.T_END); near(end.x, -254); near(end.y, 2.4); near(end.z, -66);
    const start = m.heroPose(0), d = (p) => Math.hypot(p.x, p.z - m.CENTER_Z);
    near(d(start) - d(end), 42, 1e-6); near(start.y, 7.4);
});
test('framing puts the tower tip exactly on topFrac', () => {
    const W = 1440, H = 860, camY = 2.4, dist = Math.hypot(-254, -70);
    const f = m.framing({ width: W, height: H, textBottom: 0.5, camY, dist });
    near(f.topFrac, 0.545); near(f.horizonFrac, 0.545 + 0.455 * 0.62);
    near(f.fullHeight, 2 * f.horizonFrac * H);
    const focal = (f.fullHeight / 2) / Math.tan((f.fov * Math.PI / 180) / 2);
    near((f.horizonFrac * H - focal * (m.TOWER_TIP - camY) / dist) / H, f.topFrac, 1e-9);
});
test('framing clamps topFrac at 0.74 when the text is very tall', () => {
    near(m.framing({ width: 390, height: 664, textBottom: 0.9, camY: 2.4, dist: 263 }).topFrac, 0.74);
});
test('orbit blends in while dragging, holds 1.6 s after release, then glides home', () => {
    const o = m.createOrbit(); o.dragging = true;
    m.stepOrbit(o, 0.45, 0); near(o.g, 1);
    o.dragging = false; o.releasedAt = 1000; o.yaw = 1.2;
    m.stepOrbit(o, 0.5, 2000); near(o.yaw, 1.2);                       // still holding
    for (let i = 0; i < 400; i++) m.stepOrbit(o, 1 / 60, 3000 + i * 16);
    near(o.yaw, 0, 1e-3); near(o.g, 0);
});
test('quality steps down on phones', () => {
    assert.deepEqual(m.quality({ coarse: false, width: 1440 }), { dpr: 2, shadow: 4096, reflect: 0.6, trees: 760 });
    assert.deepEqual(m.quality({ coarse: true, width: 1440 }), { dpr: 1.5, shadow: 2048, reflect: 0.5, trees: 380 });
    assert.deepEqual(m.quality({ coarse: false, width: 700 }), { dpr: 1.5, shadow: 2048, reflect: 0.5, trees: 380 });
});
test('poster when there is no WebGL, Save-Data is on, or loading took too long', () => {
    assert.equal(m.chooseMode({ webgl: true, saveData: false, elapsedMs: 800 }), '3d');
    assert.equal(m.chooseMode({ webgl: false, saveData: false, elapsedMs: 0 }), 'poster');
    assert.equal(m.chooseMode({ webgl: true, saveData: true, elapsedMs: 0 }), 'poster');
    assert.equal(m.chooseMode({ webgl: true, saveData: false, elapsedMs: 2501 }), 'poster');
});
test('the still image is due 2.5 s after navigation start, whatever is still loading', () => {
    near(m.posterDelay(0), 2500); near(m.posterDelay(1800), 700); near(m.posterDelay(3000), 0);
});
test('the still image is placed so the tower tip lands under the buttons and it still covers the hero', () => {
    const cases = [
        { width: 390, height: 664, textBottom: 406 / 664, natWidth: 1080, natHeight: 1920, tipFrac: 0.4797 },   // Khmer phone
        { width: 1280, height: 600, textBottom: 279 / 600, natWidth: 1920, natHeight: 1080, tipFrac: 0.4537 },  // short laptop
        { width: 1366, height: 657, textBottom: 0.5, natWidth: 1920, natHeight: 1080, tipFrac: 0.4537 },
        { width: 1440, height: 860, textBottom: 0.05, natWidth: 1920, natHeight: 1080, tipFrac: 0.4537 },       // tiny text block
    ];
    for (const c of cases) {
        const p = m.posterLayout(c);
        near(p.top + c.tipFrac * p.height, Math.min(0.74, c.textBottom + 0.045) * c.height, 1e-6);
        assert.ok(p.left <= 1e-9 && p.top <= 1e-9, 'no gap at the top or left');
        assert.ok(p.left + p.width >= c.width - 1e-9 && p.top + p.height >= c.height - 1e-9, 'no gap at the right or bottom');
    }
});
test('a finger only turns the temple once it clearly moves sideways', () => {
    assert.equal(m.touchIntent(3, 4), 'pending');
    assert.equal(m.touchIntent(12, 4), 'orbit');
    assert.equal(m.touchIntent(4, 12), 'scroll');
});
test('the temple opens already complete without playing the GPU-heavy stone build-up', () => {
    assert.equal(m.shouldPlayBuild({ reducedMotion: false, seenThisSession: false }), false);
    assert.equal(m.shouldPlayBuild({ reducedMotion: false, seenThisSession: true }), false);
    assert.equal(m.shouldPlayBuild({ reducedMotion: true, seenThisSession: false }), false);
});
