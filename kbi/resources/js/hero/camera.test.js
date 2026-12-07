import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { STACKED_BELOW, cameraFor, dockTags, keepInView, step, viewTarget } from './camera.js';

const scene = JSON.parse(readFileSync(new URL('./hero-shop.json', import.meta.url)));
const near = (a, b, eps = 0.05) => assert.ok(Math.abs(a - b) < eps, `${a} ≈ ${b}`);

test('every room lands exactly on the target, zoomed in, on laptop and phone', () => {
    const screens = [
        { width: 1440, height: 900, house: { x: 442, y: 92, w: 928 } },
        { width: 1280, height: 680, house: { x: 496, y: 72, w: 714 } },
        { width: 390, height: 860, house: { x: -14, y: 440, w: 445 } },
    ];
    for (const s of screens) for (const room of Object.values(scene.rooms)) {
        const houseHeight = (s.house.w * scene.frame.h) / scene.frame.w;
        const target = viewTarget({ ...s, houseTop: s.house.y, houseHeight });
        const c = cameraFor({ house: s.house, room, frame: scene.frame, target });
        assert.ok(c.scale > 1.2 && c.scale <= 4, `scale ${c.scale}`);
        near(s.house.x + c.x + (room.focus[0] / 100) * s.house.w * c.scale, target.cx, 1);
        near(s.house.y + c.y + (room.focus[1] / 100) * houseHeight * c.scale, target.cy, 1);
    }
});
test('wide screens keep the room on the right, beside the text', () => {
    assert.ok(viewTarget({ width: STACKED_BELOW, height: 700, houseTop: 0, houseHeight: 600 }).cx > STACKED_BELOW / 2);
    assert.equal(viewTarget({ width: 400, height: 800, houseTop: 400, houseHeight: 300 }).cx, 200);
});
test('a phone on its side keeps the room inside the first screen, beside the text', () => {
    const t = viewTarget({ width: 844, height: 1196, viewHeight: 390, houseTop: 480, houseHeight: 638 });
    assert.ok(t.cy + t.h / 2 <= 390 && t.cx > 422);
});
test('looking around never loses the shop and never moves a room that was just opened', () => {
    const house = { x: 442, y: 92, w: 928 };
    const target = viewTarget({ width: 1440, height: 900, houseTop: 92, houseHeight: 780 });
    const view = { house, frame: scene.frame, target };
    for (const room of Object.values(scene.rooms)) {
        const c = cameraFor({ ...view, room });
        assert.deepEqual(keepInView(c, view), c);
        for (const far of [-1e5, 1e5]) {
            const k = keepInView({ ...c, x: far, y: far }, view);
            const px = (target.cx - house.x - k.x) / (house.w * c.scale);
            assert.ok(px > 0.1 && px < 0.9, `${px}`);
        }
    }
});
test('tags of other places stay on screen, apart from each other and off the note', () => {
    const area = { left: 600, top: 100, right: 1400, bottom: 860 };
    const size = { w: 100, h: 34 };
    const note = { x: 950, y: 120, w: 120, h: 40 };
    const tags = [{ x: 900, y: -500, ...size }, { x: 930, y: -900, ...size }, { x: 5000, y: 300, ...size }, { x: 800, y: 500, ...size }];
    const out = dockTags(tags, area, [note]);
    const all = [note, ...out.map((p) => ({ ...p, ...size }))];
    out.forEach((p) => assert.ok(p.x >= 650 && p.x <= 1350 && p.y >= 117 && p.y <= 843, JSON.stringify(p)));
    all.forEach((a, i) => all.slice(i + 1).forEach((b) => assert.ok(Math.abs(a.x - b.x) >= (a.w + b.w) / 2 || Math.abs(a.y - b.y) >= (a.h + b.h) / 2)));
    assert.deepEqual(out[3], { x: 800, y: 500 });
    assert.ok(out[1].y < out[0].y, 'the higher place is docked above the lower one');
});
test('next and previous wrap round', () => {
    const order = ['orders', 'sales', 'ai'];
    assert.equal(step(order, 'ai', 1), 'orders');
    assert.equal(step(order, 'orders', -1), 'ai');
    assert.equal(step(order, 'orders', 1), 'sales');
});
test('each close-up covers the point the camera looks at', () => {
    for (const [name, r] of Object.entries(scene.rooms)) {
        const [x, y, w, h] = r.close;
        assert.ok(r.focus[0] > x && r.focus[0] < x + w && r.focus[1] > y && r.focus[1] < y + h, name);
        assert.ok(x >= 0 && y >= 0 && x + w <= 100.01 && y + h <= 100.01, name);
    }
});
