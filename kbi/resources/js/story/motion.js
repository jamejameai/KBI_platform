/*
 * "See it work" scroll motion maths — pure functions, no DOM, unit-tested with `node --test`.
 * Everything is a pure, reversible function of scroll position (never time-based).
 */

/** Silky damping rate (1 - e^(-SMOOTH_RATE * dt)): weighty, modern inertia that still tracks scroll closely. */
export const SMOOTH_RATE = 5.2;
export const SEND_THRESHOLD = 0.83;
export const AI_READY_THRESHOLD = 0.54;

export const clamp = (v, min = 0, max = 1) => Math.min(max, Math.max(min, v));
export const seg = (p, a, b) => (b <= a ? (p >= b ? 1 : 0) : clamp((p - a) / (b - a)));
export const lerp = (a, b, k) => a + (b - a) * k;

const easeOutCubic = (x) => 1 - Math.pow(1 - x, 3);
const easeOutExpo = (x) => (x >= 1 ? 1 : 1 - Math.pow(2, -8 * x));
const easeInOutCubic = (x) => (x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2);
const easeOutBack = (x) => {
    const c = 1.35;
    return 1 + (c + 1) * Math.pow(x - 1, 3) + c * Math.pow(x - 1, 2);
};

/**
 * Exponential smoothing toward a scroll target: k = 1 - e^(-SMOOTH_RATE * dt).
 * Snaps to `target` within `eps` so requestAnimationFrame stops cleanly at rest.
 */
export function smoothValue(current, target, dtSeconds, eps = 1e-4) {
    if (Math.abs(target - current) <= eps) return target;
    const dt = Math.max(0, Math.min(dtSeconds, 0.1));
    const k = 1 - Math.exp(-SMOOTH_RATE * dt);
    const next = current + (target - current) * k;
    return Math.abs(target - next) <= eps ? target : next;
}

export function isSettled(current, target, eps = 1e-4) {
    return Math.abs(target - current) <= eps;
}

/**
 * Per-block scroll progress from the block's bounding rect and viewport height:
 *   v: 0 (entering bottom) → 1 (leaving top)
 *   p: 0 → 1 screen timeline progress spread calmly across 88% of a ~118svh block so
 *      every beat plays slowly and 100% of each device remains inside the viewport through completion.
 */
export function blockProgress(rect, vh) {
    const spanV = vh + rect.height;
    const spanP = 0.88 * rect.height;
    return {
        v: spanV > 0 ? clamp((vh - rect.top) / spanV) : 0,
        p: spanP > 0 ? clamp((0.76 * vh - rect.top) / spanP) : 0,
    };
}

/**
 * Modern layered depth for a step block:
 * - Device glides with subtle buoyant weight ((v - 0.5) * 72px) so it stays comfortable in
 *   view while still always scrolling naturally with the page, plus gentle tilt and focus scale.
 * - Text moves with opposing subtle parallax and eased fade-in / fade-out.
 * - Reduced motion stays flat and fully visible.
 */
export function blockDepth(v, { reducedMotion = false } = {}) {
    if (reducedMotion) {
        return { deviceY: 0, deviceRotateX: 0, deviceScale: 1, textY: 0, textOpacity: 1 };
    }
    const offset = v - 0.5;
    const distFromCenter = Math.min(1, Math.abs(offset) * 2);
    const fadeIn = easeOutCubic(seg(v, 0.06, 0.28));
    const fadeOut = 1 - easeInOutCubic(seg(v, 0.82, 0.98));
    return {
        deviceY: offset * 72,
        deviceRotateX: -offset * 6,
        deviceScale: 1 - 0.03 * distFromCenter * distFromCenter,
        textY: -offset * 24,
        textOpacity: fadeIn * fadeOut,
    };
}

/**
 * Step 1: Phone (QR order).
 * Generous, readable pacing across p ∈ [0, 1]:
 * scan 0.04–0.24 · menu slides up 0.24–0.40 (items stagger) · add #1 0.45–0.54 ·
 * add #2 0.58–0.67 · send press 0.73–0.83 · "sent" bar 0.85–0.94.
 */
export function phoneState(p) {
    const scanLine = easeInOutCubic(seg(p, 0.04, 0.24));
    const scanActive = seg(p, 0.04, 0.09) * (1 - seg(p, 0.20, 0.25));
    const menuSlide = easeOutExpo(seg(p, 0.24, 0.40));
    const menuItems = [0, 1, 2].map((i) => easeOutCubic(seg(p, 0.28 + i * 0.035, 0.40 + i * 0.035)));
    const add1Raw = seg(p, 0.45, 0.54);
    const add2Raw = seg(p, 0.58, 0.67);
    const sendPress = seg(p, 0.73, 0.83);
    const sentBar = easeOutCubic(seg(p, 0.85, 0.94));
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
        itemCount,
        sendPress,
        sending: p >= 0.75 && p < 0.85,
        sentBar,
        orderSent,
    };
}

/**
 * Step 2: Kitchen tablet.
 * ticket lands 0.16–0.28 · bell 0.24–0.46 · move to Preparing 0.46–0.74 · timer 0.74–0.96.
 */
export function kitchenState(p) {
    const landRaw = seg(p, 0.16, 0.28);
    const bellRaw = seg(p, 0.24, 0.46);
    const moveRaw = seg(p, 0.46, 0.74);
    const move = easeInOutCubic(moveRaw);
    const shift = easeInOutCubic(seg(p, 0.48, 0.72));
    const inPrep = move >= 0.5 - 1e-9;
    const landed = p >= 0.22 - 1e-9;

    return {
        ticketOpacity: seg(p, 0.16, 0.23),
        ticketLand: easeOutBack(landRaw),
        bellAngle: bellRaw > 0 && bellRaw < 1 ? 18 * Math.sin(bellRaw * Math.PI * 5) * (1 - bellRaw) : 0,
        move,
        lift: Math.sin(Math.PI * move),
        shift,
        newCount: landed && !inPrep ? 1 : 0,
        prepCount: inPrep ? 3 : 2,
        tag: inPrep ? 'preparing' : 'new',
        timer: easeOutCubic(seg(p, 0.74, 0.96)),
    };
}

/**
 * Step 3: Laptop dashboard.
 * chart draws 0.10–0.56 · sale lands and counts 0.30–0.48 · badge pops 0.34–0.46 ·
 * profit counts 0.48–0.66 · stock ring 0.68–0.88.
 */
export function dashboardState(p) {
    const chartLine = easeInOutCubic(seg(p, 0.10, 0.56));
    const saleProgress = easeOutCubic(seg(p, 0.30, 0.48));
    const badgeRaw = seg(p, 0.34, 0.46);
    const profitProgress = easeOutCubic(seg(p, 0.48, 0.66));
    const stockProgress = easeInOutCubic(seg(p, 0.68, 0.88));

    return {
        chartLine,
        chartArea: seg(p, 0.32, 0.56),
        chartDot: seg(p, 0.50, 0.58),
        saleProgress,
        salesAmount: Math.round((187.5 + 3.25 * saleProgress) * 100) / 100,
        ordersCount: saleProgress >= 0.5 - 1e-9 ? 53 : 52,
        badgeOpacity: seg(p, 0.34, 0.41),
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
 * question types 0.10–0.38 · thinking 0.40–0.56 · answer card 0.54–0.64 ·
 * rows stagger at 0.56 + 0.055*row · net counts 0.74–0.92 · footnote 0.88–0.96.
 */
export function aiState(p, totalGraphemes = 10) {
    const typeRaw = seg(p, 0.10, 0.38);
    const typedCount = Math.round(typeRaw * totalGraphemes);
    const thinkingIn = seg(p, 0.40, 0.44);
    const thinkingOut = 1 - seg(p, 0.52, 0.56);
    const thinkingOpacity = thinkingIn * thinkingOut;
    const thinkingPhase = seg(p, 0.40, 0.56);
    const cardProgress = easeOutCubic(seg(p, 0.54, 0.64));
    const rows = [0, 1, 2, 3].map((row) => {
        const start = 0.56 + 0.055 * row;
        return easeOutCubic(seg(p, start, start + 0.10));
    });
    const netProgress = easeOutCubic(seg(p, 0.74, 0.92));

    return {
        questionOpacity: seg(p, 0.07, 0.14),
        typedCount,
        typing: p > 0.10 && p < 0.38,
        thinkingOpacity,
        thinkingPhase,
        avatarThinking: p >= 0.40 && p <= 0.56,
        cardProgress,
        rows,
        netAmount: Math.round(1710.95 * netProgress * 100) / 100,
        footnoteOpacity: seg(p, 0.88, 0.96),
    };
}

/**
 * Vertical "one order" thread: chip tracks viewport midpoint clamped between first and last node,
 * line fills down to the chip, nodes fill as passed, and label reflects order progress.
 */
export function threadState({ viewportMidY, nodeYs, phoneP, aiP = 1, reducedMotion = false }) {
    const first = nodeYs[0] ?? 0;
    const last = nodeYs[nodeYs.length - 1] ?? first;
    if (reducedMotion) {
        return {
            chipY: last,
            fill: 1,
            passed: nodeYs.map(() => true),
            labelKey: 'ai',
        };
    }
    const chipY = clamp(viewportMidY, first, last);
    const span = Math.max(1, last - first);
    const fill = clamp((chipY - first) / span);
    const passed = nodeYs.map((y) => chipY >= y - 1);

    const cut1 = (nodeYs[0] + nodeYs[1]) / 2;
    const cut2 = (nodeYs[1] + nodeYs[2]) / 2;
    const cut3 = (nodeYs[2] + nodeYs[3]) / 2;

    let labelKey;
    if (chipY >= cut3 && aiP >= AI_READY_THRESHOLD - 1e-9) {
        labelKey = 'ai';
    } else if (chipY >= cut2) {
        labelKey = 'sales';
    } else if (chipY >= cut1) {
        labelKey = 'kitchen';
    } else {
        labelKey = phoneP >= SEND_THRESHOLD - 1e-9 ? 'sent' : 'ordering';
    }

    return { chipY, fill, passed, labelKey };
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
