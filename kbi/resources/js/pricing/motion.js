// Pure rules for the home pricing growth path (resources/js/pricing/plan-path.js). Unit tested with node --test.

/** How long a price takes to count up once its stop is reached. */
export const COUNT_MS = 900;

const clamp = (x) => Math.min(1, Math.max(0, x));

/**
 * Which stops are reached and how full each line segment (stop i → stop i+1) is.
 * Desktop (horizontal): driven by where the road sits on screen — the line starts when the road is at
 * 85% of the viewport height and is full at 35%. Phones (vertical): a stop is reached when its dot
 * passes 70% of the screen, and each segment fills as the next dot approaches that line.
 */
export function roadState({ vertical, vh, roadTop, dotTops, count }) {
    const reached = [], seg = [];
    if (vertical) {
        const line = (vh * 70) / 100;
        for (let i = 0; i < count; i++) {
            reached.push(dotTops[i] <= line);
            seg.push(i < count - 1 ? clamp((line - dotTops[i]) / Math.max(1, dotTops[i + 1] - dotTops[i])) : 0);
        }
        return { reached, seg };
    }
    const raw = ((vh * 85) / 100 - roadTop) / (vh / 2);
    const pos = Math.min(raw, 1) * (count - 1);
    for (let i = 0; i < count; i++) {
        reached.push(raw >= 0 && pos >= i);
        seg.push(i < count - 1 ? clamp(pos - i) : 0);
    }
    return { reached, seg };
}

/** The price text with its number replaced by `amount`, keeping the decimals and digit grouping the server used. */
export function formatPrice(template, amount) {
    const match = /\d[\d,]*(?:\.(\d+))?/.exec(template);
    if (!match) return template;
    const decimals = match[1]?.length ?? 0;
    const text = match[0].includes(',')
        ? amount.toLocaleString('en-US', { minimumFractionDigits: decimals, maximumFractionDigits: decimals })
        : amount.toFixed(decimals);
    return template.slice(0, match.index) + text + template.slice(match.index + match[0].length);
}
