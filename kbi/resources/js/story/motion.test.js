import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as m from './motion.js';

const near = (a, b, eps = 1e-6) => assert.ok(Math.abs(a - b) < eps, `${a} ≈ ${b}`);

test('advancePlayback plays 0 to 1, freezes cleanly for HOLD_SECONDS, then auto-replays fresh', () => {
    const idle = { phase: 'idle', p: 0, hold: 0 };
    assert.deepEqual(m.advancePlayback(idle, 0.016, 4.6), idle);

    let s = { phase: 'playing', p: 0, hold: 0 };
    // Huge dt spike (e.g. background tab) is capped to 50ms so animation never jumps
    s = m.advancePlayback(s, 2.5, 5.0);
    near(s.p, 0.05 / 5.0);
    assert.equal(s.phase, 'playing');

    // Run to end of playback -> enters holding freeze at p = 1
    for (let i = 0; i < 310 && s.phase === 'playing'; i++) {
        s = m.advancePlayback(s, 1 / 60, 5.0, 1.8);
    }
    assert.deepEqual(s, { phase: 'holding', p: 1, hold: 0 });

    // Stays frozen cleanly at p = 1 during the 1.8s hold window
    for (let i = 0; i < 90; i++) {
        s = m.advancePlayback(s, 1 / 60, 5.0, 1.8);
    }
    assert.equal(s.phase, 'holding');
    near(s.p, 1);
    assert.ok(s.hold >= 1.4 && s.hold < 1.8);

    // Finishes hold -> automatically replays fresh from p = 0
    for (let i = 0; i < 25 && s.phase === 'holding'; i++) {
        s = m.advancePlayback(s, 1 / 60, 5.0, 1.8);
    }
    assert.deepEqual(s, { phase: 'playing', p: 0, hold: 0 });
});

test('viewportFraction and scrollParallax stay subtle in normal flow and flat with reduced motion', () => {
    near(m.viewportFraction({ top: 800, height: 600 }, 800), 0);
    near(m.viewportFraction({ top: 100, height: 600 }, 800), 0.5);
    near(m.viewportFraction({ top: -600, height: 600 }, 800), 1);

    const mid = m.scrollParallax(0.5);
    near(mid.deviceY, 0);
    near(mid.textY, 0);

    const entering = m.scrollParallax(0);
    near(entering.deviceY, 12);
    near(entering.textY, 5);

    const leaving = m.scrollParallax(1);
    near(leaving.deviceY, -12);
    near(leaving.textY, -5);

    assert.deepEqual(m.scrollParallax(0.1, { reducedMotion: true }), { deviceY: 0, textY: 0 });
});

test('stepBadge updates cleanly with each step timeline', () => {
    assert.deepEqual(m.stepBadge(0, 0), { key: 'ordering', done: false });
    assert.deepEqual(m.stepBadge(0, 0.5), { key: 'ordering', done: false });
    assert.deepEqual(m.stepBadge(0, 0.85), { key: 'sent', done: true });

    assert.deepEqual(m.stepBadge(1, 0.2), { key: 'kitchen', done: false });
    assert.deepEqual(m.stepBadge(1, 0.6), { key: 'kitchen', done: true });

    assert.deepEqual(m.stepBadge(2, 0.2), { key: 'sales', done: false });
    assert.deepEqual(m.stepBadge(2, 0.5), { key: 'sales', done: true });

    assert.deepEqual(m.stepBadge(3, 0.4), { key: 'ai', done: false });
    assert.deepEqual(m.stepBadge(3, 0.6), { key: 'ai', done: true });
});

test('smoothValue follows silky inertia and settles cleanly', () => {
    const dt = 1 / 60;
    const expected = 0 + (1 - 0) * (1 - Math.exp(-m.PARALLAX_SMOOTH_RATE * dt));
    near(m.smoothValue(0, 1, dt), expected, 1e-6);
    assert.equal(m.smoothValue(0.99999, 1, dt), 1);
    assert.equal(m.isSettled(0.99995, 1), true);
    assert.equal(m.isSettled(0.5, 1), false);
});

test('phoneState starts fresh, plays QR scan to sent bar, and resets cleanly', () => {
    const s0 = m.phoneState(0);
    near(s0.scanLine, 0);
    near(s0.menuSlide, 0);
    assert.deepEqual(s0.menuItems, [0, 0, 0]);
    near(s0.add1, 0);
    near(s0.add2, 0);
    assert.equal(s0.itemCount, 0);
    assert.equal(s0.sending, false);
    near(s0.sentBar, 0);
    assert.equal(s0.orderSent, false);

    const scanMid = m.phoneState(0.125);
    near(scanMid.scanLine, 0.5);
    assert.ok(scanMid.scanActive > 0.8);

    const menuMid = m.phoneState(0.32);
    assert.ok(menuMid.menuSlide > 0 && menuMid.menuSlide < 1);
    assert.ok(menuMid.menuItems[0] > menuMid.menuItems[1]);
    near(m.phoneState(0.38).menuSlide, 1);

    assert.equal(m.phoneState(0.53).itemCount, 1);
    assert.equal(m.phoneState(0.68).itemCount, 2);
    assert.equal(m.phoneState(0.78).sending, true);
    assert.equal(m.phoneState(0.78).orderSent, false);
    near(m.phoneState(0.95).sentBar, 1);
    assert.equal(m.phoneState(0.95).orderSent, true);
    // Cart bar finishes fading out before sent bar fades in (zero overlapping text)
    for (let k = 0; k <= 100; k++) {
        const s = m.phoneState(k / 100);
        assert.equal(s.cartVisible * s.cartFadeOut > 0 && s.sentBar > 0, false, `overlap at p=${k / 100}`);
    }
    assert.deepEqual(m.phoneState(0), s0);
});

test('kitchenState starts fresh, lands #1049, rings bell, moves to Preparing, and fills timer', () => {
    const start = m.kitchenState(0);
    near(start.ticketOpacity, 0);
    near(start.bellAngle, 0);
    assert.equal(start.newCount, 0);
    assert.equal(start.prepCount, 2);
    assert.equal(start.tag, 'new');

    near(m.kitchenState(0.20).ticketOpacity, 1);
    assert.equal(m.kitchenState(0.20).newCount, 1);
    assert.notEqual(m.kitchenState(0.24).bellAngle, 0);
    near(m.kitchenState(0.41).bellAngle, 0);

    const midMove = m.kitchenState(0.57);
    near(midMove.move, 0.5);
    assert.equal(midMove.newCount, 0);
    assert.equal(midMove.prepCount, 3);
    assert.equal(midMove.tag, 'preparing');

    const end = m.kitchenState(1);
    near(end.move, 1);
    near(end.shift, 1);
    near(end.timer, 1);
});

test('dashboardState starts fresh, draws chart, updates sales/orders/profit, and drops low stock', () => {
    const start = m.dashboardState(0);
    near(start.chartLine, 0);
    near(start.salesAmount, 187.5);
    assert.equal(start.ordersCount, 52);
    near(start.profitAmount, 116.3);
    assert.equal(start.stockLeft, 4);

    assert.ok(m.dashboardState(0.15).chartLine > 0);
    near(m.dashboardState(0.44).salesAmount, 190.75);
    assert.equal(m.dashboardState(0.44).ordersCount, 53);
    near(m.dashboardState(0.66).profitAmount, 118.25);

    const end = m.dashboardState(1);
    near(end.stockRingFill, 0.3);
    assert.equal(end.stockLeft, 3);
});

test('aiState starts fresh, types Khmer question, thinks, staggers answer, and counts net profit', () => {
    const total = 10;
    const start = m.aiState(0, total);
    assert.equal(start.typedCount, 0);
    near(start.cardProgress, 0);
    near(start.netAmount, 0);

    assert.ok(m.aiState(0.15, total).typedCount > 0);
    assert.equal(m.aiState(0.36, total).typedCount, total);
    assert.equal(m.aiState(0.46, total).avatarThinking, true);

    const midRows = m.aiState(0.66, total);
    assert.ok(midRows.rows[0] > midRows.rows[1]);
    assert.ok(midRows.rows[1] > midRows.rows[2]);

    const end = m.aiState(1, total);
    near(end.netAmount, 1710.95);
    near(end.footnoteOpacity, 1);
});

test('formatMoney and splitGraphemes preserve formatting and Khmer clusters', () => {
    assert.equal(m.formatMoney(190.75), '$190.75');
    assert.equal(m.formatMoney(1710.95), '$1,710.95');
    const clusters = m.splitGraphemes('ខែនេះខ្ញុំចំណេញប៉ុន្មាន?');
    assert.equal(clusters.length, 10);
    assert.equal(clusters[2], 'ខ្ញុំ');
    assert.equal(clusters[7], 'ន្មា');
});
