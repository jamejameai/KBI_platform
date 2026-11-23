import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as m from './motion.js';

const near = (a, b, eps = 1e-6) => assert.ok(Math.abs(a - b) < eps, `${a} ≈ ${b}`);

test('blockProgress computes v (0→1 across viewport) and calmer p spread over 0.88*height', () => {
    const vh = 800;
    const h = 1000;
    // Entering at bottom edge: rect.top === vh -> v = 0, p = 0
    near(m.blockProgress({ top: vh, height: h }, vh).v, 0);
    near(m.blockProgress({ top: vh, height: h }, vh).p, 0);
    // Centered: rect.top === (vh - h) / 2 = -100 -> v = 0.5
    near(m.blockProgress({ top: -100, height: h }, vh).v, 0.5);
    near(m.blockProgress({ top: -100, height: h }, vh).p, (0.76 * vh + 100) / (0.88 * h));
    // Exact p boundaries: top = 0.76*vh -> p = 0; top = 0.76*vh - 0.88*h -> p = 1
    near(m.blockProgress({ top: 0.76 * vh, height: h }, vh).p, 0);
    near(m.blockProgress({ top: 0.76 * vh - 0.88 * h, height: h }, vh).p, 1);
    near(m.blockProgress({ top: 0.76 * vh - 0.44 * h, height: h }, vh).p, 0.5);
    // Leaving at top edge: rect.top === -h -> v = 1, p = 1
    near(m.blockProgress({ top: -h, height: h }, vh).v, 1);
    near(m.blockProgress({ top: -h, height: h }, vh).p, 1);
    // Clamping outside range
    near(m.blockProgress({ top: 2000, height: h }, vh).v, 0);
    near(m.blockProgress({ top: -2000, height: h }, vh).v, 1);
});

test('blockDepth applies buoyant device depth, focus scale, and eased text fade, flat with reduced motion', () => {
    const enter = m.blockDepth(0);
    near(enter.deviceY, -36);
    near(enter.deviceRotateX, 3);
    near(enter.deviceScale, 0.97);
    near(enter.textY, 12);
    near(enter.textOpacity, 0);

    near(m.blockDepth(0.06).textOpacity, 0);
    assert.ok(m.blockDepth(0.17).textOpacity > 0.5 && m.blockDepth(0.17).textOpacity < 1);
    near(m.blockDepth(0.28).textOpacity, 1);

    const mid = m.blockDepth(0.5);
    near(mid.deviceY, 0);
    near(mid.deviceRotateX, 0);
    near(mid.deviceScale, 1);
    near(mid.textY, 0);
    near(mid.textOpacity, 1);

    near(m.blockDepth(0.82).textOpacity, 1);
    near(m.blockDepth(0.90).textOpacity, 0.5);
    near(m.blockDepth(0.98).textOpacity, 0);

    const leave = m.blockDepth(1);
    near(leave.deviceY, 36);
    near(leave.deviceRotateX, -3);
    near(leave.deviceScale, 0.97);
    near(leave.textY, -12);

    const still = m.blockDepth(0.1, { reducedMotion: true });
    assert.deepEqual(still, { deviceY: 0, deviceRotateX: 0, deviceScale: 1, textY: 0, textOpacity: 1 });
});

test('smoothValue follows silky 1 - e^(-SMOOTH_RATE*dt) inertia and settles cleanly', () => {
    const dt = 1 / 60;
    const expected = 0 + (1 - 0) * (1 - Math.exp(-m.SMOOTH_RATE * dt));
    near(m.smoothValue(0, 1, dt), expected, 1e-6);
    assert.equal(m.smoothValue(0.99999, 1, dt), 1);
    assert.equal(m.isSettled(0.99995, 1), true);
    assert.equal(m.isSettled(0.5, 1), false);
    // Smooth convergence over ~1.5 seconds
    let v = 0;
    for (let i = 0; i < 90; i++) v = m.smoothValue(v, 1, dt);
    assert.ok(v > 0.999, `converged to ${v}`);
});

test('phoneState progresses scan → menu + staggered items → add #1 → add #2 → send → sent bar and is reversible', () => {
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

    // Mid-scan (0.04-0.24)
    const scanMid = m.phoneState(0.14);
    near(scanMid.scanLine, 0.5);
    assert.ok(scanMid.scanActive > 0.5);
    near(scanMid.menuSlide, 0);

    // Menu sliding up (0.24-0.40) with staggered items
    const menuMid = m.phoneState(0.35);
    assert.ok(menuMid.menuSlide > 0 && menuMid.menuSlide < 1);
    assert.ok(menuMid.menuItems[0] > menuMid.menuItems[1]);
    assert.ok(menuMid.menuItems[1] > menuMid.menuItems[2]);
    near(m.phoneState(0.40).menuSlide, 1);

    // Add #1 (0.45-0.54)
    const after1 = m.phoneState(0.54);
    near(after1.add1, 1);
    near(after1.add2, 0);
    assert.equal(after1.itemCount, 1);
    assert.ok(after1.cartVisible > 0.99);

    // Add #2 (0.58-0.67)
    const after2 = m.phoneState(0.67);
    near(after2.add2, 1);
    assert.equal(after2.itemCount, 2);

    // Send press (0.73-0.83)
    const sending = m.phoneState(0.78);
    assert.ok(sending.sendPress > 0 && sending.sendPress < 1);
    assert.equal(sending.sending, true);
    assert.equal(sending.orderSent, false);

    // Sent bar (0.85-0.94) and finished state
    const sent = m.phoneState(0.94);
    near(sent.sentBar, 1);
    assert.equal(sent.orderSent, true);
    assert.equal(sent.sending, false);

    const end = m.phoneState(1);
    near(end.menuSlide, 1);
    assert.deepEqual(end.menuItems, [1, 1, 1]);
    near(end.add1, 1);
    near(end.add2, 1);
    near(end.sentBar, 1);
    assert.equal(end.itemCount, 2);
    assert.equal(end.orderSent, true);

    assert.deepEqual(m.phoneState(0), s0);
});

test('kitchenState drives ticket landing, bell swing, move to Preparing, counts, and timer', () => {
    const start = m.kitchenState(0.1);
    near(start.ticketOpacity, 0);
    near(start.bellAngle, 0);
    near(start.move, 0);
    near(start.shift, 0);
    assert.equal(start.newCount, 0);
    assert.equal(start.prepCount, 2);
    assert.equal(start.tag, 'new');
    near(start.timer, 0);

    // Ticket landed (0.16-0.28) & bell ringing (0.24-0.46)
    const landed = m.kitchenState(0.28);
    near(landed.ticketOpacity, 1);
    assert.equal(landed.newCount, 1);
    assert.equal(landed.prepCount, 2);
    assert.equal(landed.tag, 'new');
    assert.notEqual(m.kitchenState(0.31).bellAngle, 0);
    near(m.kitchenState(0.47).bellAngle, 0);

    // Moving to Preparing (0.46-0.74, midpoint 0.60)
    const midMove = m.kitchenState(0.60);
    near(midMove.move, 0.5);
    assert.ok(midMove.lift > 0.9);
    assert.equal(midMove.newCount, 0);
    assert.equal(midMove.prepCount, 3);
    assert.equal(midMove.tag, 'preparing');

    // Settled in Preparing & timer filling (0.74-0.96)
    const timerMid = m.kitchenState(0.85);
    near(timerMid.move, 1);
    near(timerMid.shift, 1);
    assert.ok(timerMid.timer > 0.5 && timerMid.timer < 1);

    const end = m.kitchenState(1);
    near(end.move, 1);
    near(end.shift, 1);
    near(end.timer, 1);
    assert.equal(end.newCount, 0);
    assert.equal(end.prepCount, 3);
    assert.equal(end.tag, 'preparing');
});

test('dashboardState drives chart draw, sales/orders/profit counts, badge pop, and low-stock ring', () => {
    const start = m.dashboardState(0);
    near(start.chartLine, 0);
    near(start.salesAmount, 187.5);
    assert.equal(start.ordersCount, 52);
    near(start.badgeOpacity, 0);
    near(start.profitAmount, 116.3);
    near(start.stockRingFill, 0.4);
    assert.equal(start.stockLeft, 4);

    // Chart mid-draw (0.10-0.56)
    const cMid = m.dashboardState(0.33);
    assert.ok(cMid.chartLine > 0 && cMid.chartLine < 1);

    // Sale lands (0.30-0.48) & badge pops (0.34-0.46)
    const afterSale = m.dashboardState(0.48);
    near(afterSale.salesAmount, 190.75);
    assert.equal(afterSale.ordersCount, 53);
    near(afterSale.badgeOpacity, 1);
    near(afterSale.profitAmount, 116.3);

    // Profit counts (0.48-0.66)
    const afterProfit = m.dashboardState(0.66);
    near(afterProfit.profitAmount, 118.25);
    near(afterProfit.chartLine, 1);
    assert.equal(afterProfit.stockLeft, 4);

    // Low stock ring (0.68-0.88)
    const end = m.dashboardState(1);
    near(end.stockRingFill, 0.3);
    assert.equal(end.stockLeft, 3);
    near(end.salesAmount, 190.75);
    near(end.profitAmount, 118.25);
});

test('aiState types question, shows thinking dots, staggers answer rows, counts net profit, and shows footnote', () => {
    const total = 10;
    const start = m.aiState(0, total);
    assert.equal(start.typedCount, 0);
    near(start.thinkingOpacity, 0);
    assert.equal(start.avatarThinking, false);
    near(start.cardProgress, 0);
    assert.deepEqual(start.rows, [0, 0, 0, 0]);
    near(start.netAmount, 0);
    near(start.footnoteOpacity, 0);

    // Typing (0.10-0.38)
    const midType = m.aiState(0.24, total);
    assert.ok(midType.typedCount > 0 && midType.typedCount < total);
    assert.equal(midType.typing, true);
    assert.equal(m.aiState(0.38, total).typedCount, total);

    // Thinking (0.40-0.56)
    const think = m.aiState(0.48, total);
    assert.ok(think.thinkingOpacity > 0.9);
    assert.equal(think.avatarThinking, true);
    near(think.cardProgress, 0);

    // Answer card (0.54-0.64) & staggered rows (0.56 + 0.055*row)
    const midRows = m.aiState(0.68, total);
    near(midRows.cardProgress, 1);
    assert.ok(midRows.rows[0] > midRows.rows[1], 'row 0 ahead of row 1');
    assert.ok(midRows.rows[1] > midRows.rows[2], 'row 1 ahead of row 2');
    assert.equal(midRows.rows[3], 0, 'row 3 starts at 0.725');
    assert.equal(midRows.avatarThinking, false);

    // Net profit counts (0.74-0.92) and footnote (0.88-0.96)
    const midNet = m.aiState(0.83, total);
    assert.ok(midNet.netAmount > 0 && midNet.netAmount < 1710.95);
    near(midNet.footnoteOpacity, 0);

    const end = m.aiState(1, total);
    assert.equal(end.typedCount, total);
    assert.equal(end.typing, false);
    near(end.thinkingOpacity, 0);
    near(end.cardProgress, 1);
    assert.deepEqual(end.rows, [1, 1, 1, 1]);
    near(end.netAmount, 1710.95);
    near(end.footnoteOpacity, 1);
});

test('threadState clamps chip between first and last node, fills line & nodes, and switches labels', () => {
    const nodeYs = [400, 1200, 2000, 2800];

    const top = m.threadState({ viewportMidY: 100, nodeYs, phoneP: 0.3 });
    near(top.chipY, 400);
    near(top.fill, 0);
    assert.deepEqual(top.passed, [true, false, false, false]);
    assert.equal(top.labelKey, 'ordering');

    // Still ordering while pressing Send (0.80 < SEND_THRESHOLD 0.83)
    assert.equal(m.threadState({ viewportMidY: 500, nodeYs, phoneP: 0.80 }).labelKey, 'ordering');

    // Switches to #1049 once sent (phoneP >= 0.83)
    const afterSend = m.threadState({ viewportMidY: 500, nodeYs, phoneP: 0.85 });
    near(afterSend.chipY, 500);
    near(afterSend.fill, 100 / 2400);
    assert.equal(afterSend.labelKey, 'sent');

    const step2 = m.threadState({ viewportMidY: 1200, nodeYs, phoneP: 1 });
    near(step2.chipY, 1200);
    near(step2.fill, 800 / 2400);
    assert.deepEqual(step2.passed, [true, true, false, false]);
    assert.equal(step2.labelKey, 'kitchen');

    const step3 = m.threadState({ viewportMidY: 2000, nodeYs, phoneP: 1 });
    near(step3.chipY, 2000);
    near(step3.fill, 1600 / 2400);
    assert.deepEqual(step3.passed, [true, true, true, false]);
    assert.equal(step3.labelKey, 'sales');

    // Entering step 4 while AI is still thinking (aiP < 0.54) waits before saying "Answer ready"
    assert.equal(m.threadState({ viewportMidY: 2500, nodeYs, phoneP: 1, aiP: 0.45 }).labelKey, 'sales');
    assert.equal(m.threadState({ viewportMidY: 2500, nodeYs, phoneP: 1, aiP: 0.55 }).labelKey, 'ai');

    const bottom = m.threadState({ viewportMidY: 4000, nodeYs, phoneP: 1, aiP: 1 });
    near(bottom.chipY, 2800);
    near(bottom.fill, 1);
    assert.deepEqual(bottom.passed, [true, true, true, true]);
    assert.equal(bottom.labelKey, 'ai');

    const reduced = m.threadState({ viewportMidY: 100, nodeYs, phoneP: 0, reducedMotion: true });
    near(reduced.chipY, 2800);
    near(reduced.fill, 1);
    assert.deepEqual(reduced.passed, [true, true, true, true]);
    assert.equal(reduced.labelKey, 'ai');
});

test('formatMoney formats US dollars with commas and two decimals', () => {
    assert.equal(m.formatMoney(187.5), '$187.50');
    assert.equal(m.formatMoney(190.75), '$190.75');
    assert.equal(m.formatMoney(1710.95), '$1,710.95');
    assert.equal(m.formatMoney(0), '$0.00');
});

test('splitGraphemes keeps Khmer subscript and vowel clusters intact', () => {
    const clusters = m.splitGraphemes('ខែនេះខ្ញុំចំណេញប៉ុន្មាន?');
    assert.equal(clusters.join(''), 'ខែនេះខ្ញុំចំណេញប៉ុន្មាន?');
    assert.equal(clusters.length, 10);
    assert.equal(clusters[2], 'ខ្ញុំ');
    assert.equal(clusters[7], 'ន្មា');
});
