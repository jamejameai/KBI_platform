/*
 * "See it work" motion maths — pure functions, no DOM, unit-tested with `node --test`.
 * Each of the four live-device steps sits in clean, normal page flow (zero sticky pinning):
 *   - Arrives completely fresh at p = 0 and enters with gentle scroll-matched parallax.
 *   - Once scrolled into view, auto-plays calmly from p = 0 → 1 over STEP_DURATIONS[i] seconds,
 *     holds cleanly on the finished result for HOLD_SECONDS (~1.8s), then auto-replays fresh.
 *   - Stops cleanly when scrolled out of view (0% offscreen GPU).
 *   - Reduced motion / no-JS renders directly in the clean finished state (p = 1).
 */

/** Calm, unhurried playback duration in seconds for each of the four steps (Phone, Kitchen, Laptop, AI). */
export const STEP_DURATIONS = [5.0, 4.6, 4.6, 5.2];
/** Calm freeze duration (seconds) on the finished frame before auto-replaying fresh from 0%. */
export const HOLD_SECONDS = 1.8;
/** Responsive damping rate for gentle scroll parallax settling. */
export const PARALLAX_SMOOTH_RATE = 8.0;
export const SEND_THRESHOLD = 0.83;
export const KITCHEN_READY_THRESHOLD = 0.57;
export const SALES_READY_THRESHOLD = 0.44;
export const AI_READY_THRESHOLD = 0.54;

export const clamp = (v, min = 0, max = 1) => Math.min(max, Math.max(min, v));
export const seg = (p, a, b) => (b <= a ? (p >= b ? 1 : 0) : clamp((p - a) / (b - a)));
export const lerp = (a, b, k) => a + (b - a) * k;

const easeOutCubic = (x) => 1 - Math.pow(1 - x, 3);
const easeOutExpo = (x) => (x >= 1 ? 1 : 1 - Math.pow(2, -8 * x));
const easeInOutCubic = (x) => (x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2);
const easeOutBack = (x) => {
    const c = 1.3;
    return 1 + (c + 1) * Math.pow(x - 1, 3) + c * Math.pow(x - 1, 2);
};

/**
 * Exponential smoothing toward a scroll parallax target so wheel scroll stays silky
 * and requestAnimationFrame stops cleanly once settled.
 */
export function smoothValue(current, target, dtSeconds, eps = 1e-4) {
    if (Math.abs(target - current) <= eps) return target;
    const dt = Math.max(0, Math.min(dtSeconds, 0.1));
    const k = 1 - Math.exp(-PARALLAX_SMOOTH_RATE * dt);
    const next = current + (target - current) * k;
    return Math.abs(target - next) <= eps ? target : next;
}

export function isSettled(current, target, eps = 1e-4) {
    return Math.abs(target - current) <= eps;
}

/**
 * Pure playback stepper for a single step's auto-play + hold + auto-replay cycle.
 * Clamps dt to 50ms so tab switches or frame hiccups never jump the animation.
 *   idle    → stays fresh at p = 0 until scrolled into view
 *   playing → advances 0 → 1 over durationSeconds, then enters holding
 *   holding → freezes cleanly at p = 1 for holdSeconds (~1.8s), then resets to playing at p = 0
 */
export function advancePlayback(state, dtSeconds, durationSeconds, holdSeconds = HOLD_SECONDS) {
    if (state.phase === 'idle') return state;
    const dt = Math.max(0, Math.min(dtSeconds, 0.05));
    if (state.phase === 'playing') {
        const dur = Math.max(0.1, durationSeconds);
        const nextP = clamp(state.p + dt / dur);
        if (nextP >= 1) {
            return { phase: 'holding', p: 1, hold: 0 };
        }
        return { phase: 'playing', p: nextP, hold: 0 };
    }
    if (state.phase === 'holding') {
        const nextHold = (state.hold ?? 0) + dt;
        if (nextHold >= Math.max(0, holdSeconds)) {
            return { phase: 'playing', p: 0, hold: 0 };
        }
        return { phase: 'holding', p: 1, hold: nextHold };
    }
    return state;
}

/**
 * Normalized viewport travel fraction v: 0 (entering bottom) → 0.5 (centered) → 1 (leaving top).
 */
export function viewportFraction(rect, vh) {
    const safeVh = Math.max(1, vh);
    const span = safeVh + Math.max(1, rect.height);
    return clamp((safeVh - rect.top) / span);
}

/**
 * Subtle, Apple-like scroll parallax coupled to normal page flow (±12px device, ±5px copy).
 * Always crisp and flat when reducedMotion is active.
 */
export function scrollParallax(v, { reducedMotion = false } = {}) {
    if (reducedMotion) {
        return { deviceY: 0, textY: 0 };
    }
    const offset = 0.5 - clamp(v);
    return {
        deviceY: offset * 24,
        textY: offset * 10,
    };
}

/**
 * Status pill state embedded neatly inside each step's copy block.
 * Step 0 switches from 'ordering' → 'sent' once Send order is pressed; steps 1–3 turn green
 * as their main business event lands.
 */
export function stepBadge(stepIndex, p) {
    if (stepIndex === 0) {
        const sent = p >= SEND_THRESHOLD - 1e-9;
        return { key: sent ? 'sent' : 'ordering', done: sent };
    }
    if (stepIndex === 1) {
        return { key: 'kitchen', done: p >= KITCHEN_READY_THRESHOLD - 1e-9 };
    }
    if (stepIndex === 2) {
        return { key: 'sales', done: p >= SALES_READY_THRESHOLD - 1e-9 };
    }
    return { key: 'ai', done: p >= AI_READY_THRESHOLD - 1e-9 };
}

/**
 * Step 1: Phone (QR order).
 * Starts 100% fresh at p = 0 (Table 7 QR viewfinder) and plays calmly:
 * scan 0.03–0.22 · menu slides up 0.22–0.38 · add #1 0.43–0.53 · add #2 0.58–0.68 ·
 * send press 0.73–0.83 · "sent" bar 0.85–0.95.
 */
export function phoneState(p) {
    const scanLine = easeInOutCubic(seg(p, 0.03, 0.22));
    const scanActive = seg(p, 0.02, 0.07) * (1 - seg(p, 0.19, 0.24));
    const menuSlide = easeOutExpo(seg(p, 0.22, 0.38));
    const menuItems = [0, 1, 2].map((i) => easeOutCubic(seg(p, 0.26 + i * 0.035, 0.38 + i * 0.035)));
    const add1Raw = seg(p, 0.43, 0.53);
    const add2Raw = seg(p, 0.58, 0.68);
    const sendPress = seg(p, 0.73, 0.83);
    const cartFadeOut = 1 - seg(p, 0.83, 0.87);
    const sentBar = easeOutCubic(seg(p, 0.87, 0.95));
    const itemCount = add2Raw >= 0.5 - 1e-9 ? 2 : add1Raw >= 0.5 - 1e-9 ? 1 : 0;
    const orderSent = p >= SEND_THRESHOLD - 1e-9;

    return {
        scanLine,
        scanActive,
        menuSlide,
        menuItems,
        add1: easeOutCubic(add1Raw),
        add1Pulse: Math.sin(Math.PI * add1Raw),
        add2: easeOutCubic(add2Raw),
        add2Pulse: Math.sin(Math.PI * add2Raw),
        cartVisible: easeOutCubic(add1Raw),
        cartFadeOut,
        itemCount,
        sendPress,
        sending: p >= 0.75 && p < 0.87,
        sentBar,
        orderSent,
    };
}

/**
 * Step 2: Kitchen tablet.
 * Starts fresh (New 0 / Preparing 2 / Ready 1):
 * ticket lands 0.06–0.20 · bell 0.16–0.40 · move to Preparing 0.42–0.72 · timer 0.72–0.96.
 */
export function kitchenState(p) {
    const landRaw = seg(p, 0.06, 0.20);
    const bellRaw = seg(p, 0.16, 0.40);
    const moveRaw = seg(p, 0.42, 0.72);
    const move = easeInOutCubic(moveRaw);
    const shift = easeInOutCubic(seg(p, 0.44, 0.70));
    const inPrep = move >= 0.5 - 1e-9;
    const landed = p >= 0.12 - 1e-9;

    return {
        ticketOpacity: seg(p, 0.06, 0.14),
        ticketLand: easeOutBack(landRaw),
        bellAngle: bellRaw > 0 && bellRaw < 1 ? 18 * Math.sin(bellRaw * Math.PI * 5) * (1 - bellRaw) : 0,
        move,
        lift: Math.sin(Math.PI * move),
        shift,
        newCount: landed && !inPrep ? 1 : 0,
        prepCount: inPrep ? 3 : 2,
        tag: inPrep ? 'preparing' : 'new',
        timer: easeOutCubic(seg(p, 0.72, 0.96)),
    };
}

/**
 * Step 3: Laptop dashboard.
 * Starts fresh ($187.50 / 52 / $116.30 / 4 left / empty chart):
 * chart draws 0.04–0.54 · sale lands and counts 0.24–0.44 · badge pops 0.28–0.42 ·
 * profit counts 0.46–0.66 · stock ring 0.68–0.90.
 */
export function dashboardState(p) {
    const chartLine = easeInOutCubic(seg(p, 0.04, 0.54));
    const saleProgress = easeOutCubic(seg(p, 0.24, 0.44));
    const badgeRaw = seg(p, 0.28, 0.42);
    const profitProgress = easeOutCubic(seg(p, 0.46, 0.66));
    const stockProgress = easeInOutCubic(seg(p, 0.68, 0.90));

    return {
        chartLine,
        chartArea: seg(p, 0.28, 0.54),
        chartDot: seg(p, 0.48, 0.56),
        saleProgress,
        salesAmount: Math.round((187.5 + 3.25 * saleProgress) * 100) / 100,
        ordersCount: saleProgress >= 0.5 - 1e-9 ? 53 : 52,
        badgeOpacity: seg(p, 0.28, 0.36),
        badgeScale: 0.78 + 0.22 * easeOutBack(badgeRaw),
        profitProgress,
        profitAmount: Math.round((116.3 + 1.95 * profitProgress) * 100) / 100,
        stockProgress,
        stockRingFill: 0.4 - 0.1 * stockProgress,
        stockLeft: stockProgress >= 0.5 - 1e-9 ? 3 : 4,
    };
}

/**
 * Step 4: Phone (AI assistant, dark screen).
 * Starts fresh (empty dark chat):
 * question types 0.05–0.36 · thinking 0.38–0.54 · answer card 0.52–0.62 ·
 * rows stagger at 0.54 + 0.055*row · net counts 0.74–0.92 · footnote 0.88–0.96.
 */
export function aiState(p, totalGraphemes = 10) {
    const typeRaw = seg(p, 0.05, 0.36);
    const typedCount = Math.round(typeRaw * totalGraphemes);
    const thinkingIn = seg(p, 0.38, 0.42);
    const thinkingOut = 1 - seg(p, 0.51, 0.54);
    const thinkingOpacity = thinkingIn * thinkingOut;
    const thinkingPhase = seg(p, 0.38, 0.54);
    const cardProgress = easeOutCubic(seg(p, 0.52, 0.62));
    const rows = [0, 1, 2, 3].map((row) => {
        const start = 0.54 + 0.055 * row;
        return easeOutCubic(seg(p, start, start + 0.10));
    });
    const netProgress = easeOutCubic(seg(p, 0.74, 0.92));

    return {
        questionOpacity: seg(p, 0.03, 0.10),
        typedCount,
        typing: p > 0.05 && p < 0.36,
        thinkingOpacity,
        thinkingPhase,
        avatarThinking: p >= 0.38 && p <= 0.54,
        cardProgress,
        rows,
        netAmount: Math.round(1710.95 * netProgress * 100) / 100,
        footnoteOpacity: seg(p, 0.88, 0.96),
    };
}

/** Split text into grapheme clusters so Khmer consonants, subscripts and vowels stay intact. */
export function splitGraphemes(text, locale = 'km') {
    if (typeof Intl !== 'undefined' && typeof Intl.Segmenter === 'function') {
        return [...new Intl.Segmenter(locale, { granularity: 'grapheme' }).segment(text)].map((s) => s.segment);
    }
    return Array.from(text);
}

/** Format US dollar amount with grouping separators and two decimals. */
export function formatMoney(amount) {
    return '$' + amount.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
}
