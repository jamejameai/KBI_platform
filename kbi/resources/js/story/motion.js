/*
 * "See it work" scroll motion maths — pure functions, no DOM, unit-tested with `node --test`.
 * Everything is a pure, reversible function of scroll position (never time-based).
 */

export const SMOOTH_RATE = 12;
export const SEND_THRESHOLD = 0.78;

export const clamp = (v, min = 0, max = 1) => Math.min(max, Math.max(min, v));
export const seg = (p, a, b) => (b <= a ? (p >= b ? 1 : 0) : clamp((p - a) / (b - a)));
export const lerp = (a, b, k) => a + (b - a) * k;

const easeOutCubic = (x) => 1 - Math.pow(1 - x, 3);
const easeInOutCubic = (x) => (x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2);
const easeOutBack = (x) => {
    const c = 1.5;
    return 1 + (c + 1) * Math.pow(x - 1, 3) + c * Math.pow(x - 1, 2);
};

/**
 * Exponential smoothing toward a scroll target: k = 1 - e^(-12 * dt).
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
 *   p: 0 → 1 screen timeline progress
 */
export function blockProgress(rect, vh) {
    const spanV = vh + rect.height;
    const spanP = 0.8 * rect.height;
    return {
        v: spanV > 0 ? clamp((vh - rect.top) / spanV) : 0,
        p: spanP > 0 ? clamp((0.78 * vh - rect.top) / spanP) : 0,
    };
}

/**
 * Parallax depth and text visibility for a step block.
 * Reduced motion stays flat and fully visible.
 */
export function blockDepth(v, { reducedMotion = false } = {}) {
    if (reducedMotion) {
        return { deviceY: 0, deviceRotateX: 0, textY: 0, textOpacity: 1 };
    }
    const centered = 0.5 - v;
    const fadeIn = seg(v, 0.05, 0.25);
    const fadeOut = 1 - seg(v, 0.85, 1);
    return {
        deviceY: centered * 60,
        deviceRotateX: centered * 8,
        textY: centered * 30,
        textOpacity: fadeIn * fadeOut,
    };
}

/**
 * Step 1: Phone (QR order).
 * scan 0.04–0.26 · menu slides up 0.26–0.38 · add #1 0.44–0.50 · add #2 0.56–0.62 ·
 * send press 0.70–0.78 · "sent" bar 0.80–0.86.
 */
export function phoneState(p) {
    const scanLine = seg(p, 0.04, 0.26);
    const scanActive = seg(p, 0.04, 0.08) * (1 - seg(p, 0.22, 0.26));
    const menuSlide = easeOutCubic(seg(p, 0.26, 0.38));
    const add1Raw = seg(p, 0.44, 0.50);
    const add2Raw = seg(p, 0.56, 0.62);
    const sendPress = seg(p, 0.70, 0.78);
    const sentBar = easeOutCubic(seg(p, 0.80, 0.86));
    const itemCount = add2Raw >= 0.5 ? 2 : add1Raw >= 0.5 ? 1 : 0;
    const orderSent = p >= SEND_THRESHOLD;

    return {
        scanLine,
        scanActive,
        menuSlide,
        add1: easeOutCubic(add1Raw),
        add1Pulse: Math.sin(Math.PI * add1Raw),
        add2: easeOutCubic(add2Raw),
        add2Pulse: Math.sin(Math.PI * add2Raw),
        cartVisible: easeOutCubic(add1Raw),
        itemCount,
        sendPress,
        sending: p >= 0.72 && p < 0.80,
        sentBar,
        orderSent,
    };
}

/**
 * Step 2: Kitchen tablet.
 * ticket lands 0.20–0.30 · bell 0.26–0.44 · move to Preparing 0.46–0.70 · timer 0.72–0.96.
 */
export function kitchenState(p) {
    const landRaw = seg(p, 0.20, 0.30);
    const bellRaw = seg(p, 0.26, 0.44);
    const moveRaw = seg(p, 0.46, 0.70);
    const move = easeInOutCubic(moveRaw);
    const shift = easeInOutCubic(seg(p, 0.46, 0.68));
    const inPrep = move >= 0.5 - 1e-9;
    const landed = p >= 0.25 - 1e-9;

    return {
        ticketOpacity: seg(p, 0.20, 0.26),
        ticketLand: easeOutBack(landRaw),
        bellAngle: bellRaw > 0 && bellRaw < 1 ? 18 * Math.sin(bellRaw * Math.PI * 5) * (1 - bellRaw) : 0,
        move,
        lift: Math.sin(Math.PI * move),
        shift,
        newCount: landed && !inPrep ? 1 : 0,
        prepCount: inPrep ? 3 : 2,
        tag: inPrep ? 'preparing' : 'new',
        timer: seg(p, 0.72, 0.96),
    };
}

/**
 * Step 3: Laptop dashboard.
 * chart draws 0.12–0.50 · sale lands and counts 0.28–0.42 · badge pops 0.30–0.40 ·
 * profit counts 0.42–0.56 · stock ring 0.64–0.80.
 */
export function dashboardState(p) {
    const chartLine = easeInOutCubic(seg(p, 0.12, 0.50));
    const saleProgress = easeOutCubic(seg(p, 0.28, 0.42));
    const badgeRaw = seg(p, 0.30, 0.40);
    const profitProgress = easeOutCubic(seg(p, 0.42, 0.56));
    const stockProgress = easeInOutCubic(seg(p, 0.64, 0.80));

    return {
        chartLine,
        chartArea: seg(p, 0.30, 0.50),
        chartDot: seg(p, 0.46, 0.52),
        saleProgress,
        salesAmount: Math.round((187.5 + 3.25 * saleProgress) * 100) / 100,
        ordersCount: saleProgress >= 0.5 ? 53 : 52,
        badgeOpacity: seg(p, 0.30, 0.36),
        badgeScale: 0.78 + 0.22 * easeOutBack(badgeRaw),
        profitProgress,
        profitAmount: Math.round((116.3 + 1.95 * profitProgress) * 100) / 100,
        stockProgress,
        stockRingFill: 0.4 - 0.1 * stockProgress,
        stockLeft: stockProgress >= 0.5 ? 3 : 4,
    };
}

/**
 * Step 4: Phone (AI assistant, dark screen).
 * question types 0.12–0.36 · thinking 0.38–0.54 · answer card 0.52–0.60 ·
 * rows stagger at 0.54 + 0.05*row · net counts 0.72–0.90 · footnote 0.86–0.94.
 */
export function aiState(p, totalGraphemes = 10) {
    const typeRaw = seg(p, 0.12, 0.36);
    const typedCount = Math.round(typeRaw * totalGraphemes);
    const thinkingIn = seg(p, 0.38, 0.42);
    const thinkingOut = 1 - seg(p, 0.51, 0.54);
    const thinkingOpacity = thinkingIn * thinkingOut;
    const thinkingPhase = seg(p, 0.38, 0.54);
    const cardProgress = easeOutCubic(seg(p, 0.52, 0.60));
    const rows = [0, 1, 2, 3].map((row) => {
        const start = 0.54 + 0.05 * row;
        return easeOutCubic(seg(p, start, start + 0.08));
    });
    const netProgress = easeOutCubic(seg(p, 0.72, 0.90));

    return {
        questionOpacity: seg(p, 0.08, 0.14),
        typedCount,
        typing: p > 0.12 && p < 0.36,
        thinkingOpacity,
        thinkingPhase,
        avatarThinking: p >= 0.38 && p <= 0.54,
        cardProgress,
        rows,
        netAmount: Math.round(1710.95 * netProgress * 100) / 100,
        footnoteOpacity: seg(p, 0.86, 0.94),
    };
}

/**
 * Vertical "one order" thread: chip tracks viewport midpoint clamped between first and last node,
 * line fills down to the chip, nodes fill as passed, and label reflects order progress.
 */
export function threadState({ viewportMidY, nodeYs, phoneP, reducedMotion = false }) {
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
    if (chipY >= cut3) {
        labelKey = 'ai';
    } else if (chipY >= cut2) {
        labelKey = 'sales';
    } else if (chipY >= cut1) {
        labelKey = 'kitchen';
    } else {
        labelKey = phoneP >= SEND_THRESHOLD ? 'sent' : 'ordering';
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
