/*
 * Turning the shop: pure functions, unit-tested with `node --test`.
 * The shop was photographed once per degree (resources/js/hero-shop). The page shows the nearest picture it has
 * and works out with the same lens where every label and room sits in it.
 */
const round = (v) => Math.round(v * 1000) / 1000;

export const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));

/** Scene point [x, y, z] -> [left, top] in percent of the picture, for a shop turned by `turn` degrees. */
export function projector({ frame, lens }, turn) {
    const a = ((lens.round + turn) * Math.PI) / 180;
    const sin = Math.sin(a);
    const cos = Math.cos(a);
    return ([x, y, z]) => {
        const k = lens.dist / (lens.dist + x * sin - z * cos);
        return [round(((lens.cx + (x * cos + z * sin) * k) / frame.w) * 100), round(((lens.horizon + (lens.height - y) * k) / frame.h) * 100)];
    };
}

/** The turn pictures to use on this screen: one per degree, or every second one on small screens. Never 0: that is the resting house. */
export function turnSteps({ min, max }, every = 1) {
    const all = [];
    for (let t = min; t <= max; t++) if (t !== 0 && t % every === 0) all.push(t);
    return all;
}

/** Few pictures first (a wide grid plus the small swing that shows the shop can turn), then the rest, coarse to fine. */
export function loadPlan(steps, swing) {
    const first = steps.filter((t) => t % 6 === 0 || (t < 0 && t >= -swing));
    const rest = steps.filter((t) => !first.includes(t)).sort((a, b) => (a % 2 !== 0) - (b % 2 !== 0) || Math.abs(a) - Math.abs(b));
    return { first, rest };
}

/** The available angle closest to `turn`; the resting view (0) is always available. */
export function nearest(available, turn) {
    let best = 0;
    for (const t of available) if (Math.abs(t - turn) < Math.abs(best - turn)) best = t;
    return best;
}
