import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { loadPlan, nearest, projector, turnSteps } from './turn.js';

const scene = JSON.parse(readFileSync(new URL('./hero-shop.json', import.meta.url)));

test('at rest, every label and room area sits exactly where the renderer put it', () => {
    const p = projector(scene, 0);
    for (const [name, r] of Object.entries(scene.rooms)) {
        for (const [at, rendered] of [[r.at.label, r.label], [r.at.chip, r.chip], ...r.at.area.map((a, i) => [a, r.area[i]])]) {
            p(at).forEach((v, i) => assert.ok(Math.abs(v - rendered[i]) < 0.01, `${name}: ${v} ≈ ${rendered[i]}`));
        }
    }
});
test('every label stays inside the picture at every angle', () => {
    for (let t = scene.turn.min; t <= scene.turn.max; t++) for (const r of Object.values(scene.rooms)) for (const at of [r.at.label, r.at.chip]) {
        const [x, y] = projector(scene, t)(at);
        assert.ok(x > 0 && x < 95 && y > 0 && y < 97, `${t}°: ${x}, ${y}`);
    }
});
test('there is a large and a small picture for every degree', () => {
    for (let n = 0; n <= scene.turn.max - scene.turn.min; n++) for (const w of [1280, 800]) {
        assert.ok(existsSync(new URL(`../../../public/images/shop/turn-${n}-${w}.webp`, import.meta.url)), `${n}-${w}`);
    }
});
test('the load plan fetches each picture once, few of them first', () => {
    for (const every of [1, 2]) {
        const steps = turnSteps(scene.turn, every);
        const { first, rest } = loadPlan(steps, 7);
        assert.deepEqual([...first, ...rest].sort((a, b) => a - b), steps);
        assert.ok(first.length < steps.length / 2 && first.includes(-6) && first.includes(scene.turn.min) && !steps.includes(0));
    }
});
test('the nearest picture falls back to the resting house', () => {
    assert.equal(nearest([], -12), 0);
    assert.equal(nearest([-12, 6], -9), -12);
    assert.equal(nearest([-12, 6], 2), 0);
});
