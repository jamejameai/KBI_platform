/* Renders every image the hero needs, plus resources/js/hero/hero-shop.json (where labels, rooms and the line sit). */
import { LAYERS, at } from './model.js';
import { createStudio, FRAME, LENS } from './studio.js';

const studio = createStudio(), P = (p) => studio.project(p), log = (t) => { document.querySelector('#log').textContent = t; };
const save = (name, body) => fetch(`/save/${name}`, { method: 'POST', body });
const webp = (c, q) => new Promise((ok) => c.toBlob(ok, 'image/webp', q));
/** Fade the outer 5% so the ground shadow never ends in a straight line. */
function feather(c) {
    const g = c.getContext('2d'); g.globalCompositeOperation = 'destination-in';
    for (const [x, y] of [[c.width, 0], [0, c.height]]) { const l = g.createLinearGradient(0, 0, x, y); l.addColorStop(0, 'transparent'); l.addColorStop(0.045, '#000'); l.addColorStop(0.955, '#000'); l.addColorStop(1, 'transparent'); g.fillStyle = l; g.fillRect(0, 0, c.width, c.height); }
    return c;
}
/** The same fade, but only for the ground shadow: in the turned views the shop itself may come close to the edge. */
function featherShadow(c, turn) {
    const g = c.getContext('2d'), im = g.getImageData(0, 0, c.width, c.height), d = im.data, soft = (v, right = 0.1) => Math.min(1, v / 0.1, (1 - v) / right), right = 0.1 + 0.12 * Math.min(1, Math.max(0, -turn / 12));   // turned left, the long shadow runs out on the right
    for (let y = 0, i = 3; y < c.height; y++) for (let x = 0; x < c.width; x++, i += 4) if (d[i] < 150) { const f = soft(x / c.width, right) * soft(y / c.height); d[i] *= f * (2 - f); }
    g.putImageData(im, 0, 0);
    return c;
}
/** How far the shop can be turned, in degrees from the resting view; one picture per degree. */
const TURN = { min: -24, max: 20 };
const shrink = (c, w) => { const o = document.createElement('canvas'); o.width = w; o.height = Math.round(c.height * w / c.width); const g = o.getContext('2d'); g.imageSmoothingQuality = 'high'; g.drawImage(c, 0, 0, o.width, o.height); return o; };

/* Rooms in metres. area: what can be clicked. focus + span: where the camera goes and how much (in frame units) it shows.
   label: where the thin label line starts. chip: label position on phones. tag: the small live note. */
const floorArea = (y0, y1) => [[0, y0, 4.4], [11, y0, 4.4], [11, y1, 4.4], [0, y1, 4.4], [-0.15, y1, 0], [-1.15, y0 + 1, 0], [-1.15, y0, 4.4]];
/** The open face of a floor: what lights up when the pointer is over the (larger) click area. */
const face = (y0, y1) => [[0, y0, 4.4], [11, y0, 4.4], [11, y1, 4.4], [0, y1, 4.4]];
export const ROOMS = {
    orders: { outline: [], area: [[-4.6, 0, -0.4], [-4.6, 0, 4.9], [-0.3, 0, 4.9], [-1.9, 2, 4.4], [-1.9, 2.2, 0]], focus: [-2.9, 0.95, 2.3], span: 54, label: [-4.6, 0.03, 2.7], chip: [-3, 2, 2.1], tag: [-2.75, 1.35, 3.1] },
    sales: { outline: face(0.2, 3.3), area: [[0, 0.2, 4.4], [11, 0.2, 4.4], [11, 3.3, 4.4], [0, 3.3, 4.4]], focus: [4.5, 1.5, 2.9], span: 70, label: [11, 1.9, 4.4], chip: [8.3, 2.2, 2.2], tag: [4.35, 1.85, 3] },
    stock: { outline: face(3.55, 6.6), area: floorArea(3.55, 6.6), focus: [4.2, 4.95, 2.4], span: 74, label: [11, 5.2, 4.4], chip: [8.6, 5.8, 2.2], tag: [1.95, 4.7, 2.95] },
    finance: { outline: face(6.85, 9.9), area: floorArea(6.85, 9.9), focus: [4.5, 8.05, 2.5], span: 70, label: [11, 8.5, 4.4], chip: [8.9, 9, 2.2], tag: [4.2, 8.6, 2.4] },
    ai: { outline: [], area: [[0, 10.15, 4.4], [11, 10.15, 4.4], [11, 10.9, 0], [9.85, 11.2, 2.65], [9.85, 12.6, 2.65], [7.95, 12.6, 1.85], [7.9, 11, 0], [0, 10.9, 0]], focus: [8.4, 11.5, 2.2], span: 66, label: [9.72, 11.95, 2.57], chip: [8.9, 13.1, 2.2], tag: [8.9, 12.6, 2.2] },
};
/** Close-up window for a room, in frame units, kept inside the frame. */
function windowFor(room) {
    const [fx, fy] = P(room.focus), w = room.span * 1.5, h = w * 0.8, cx = fx / 100 * FRAME.w, cy = fy / 100 * FRAME.h;
    return { x: Math.max(0, Math.min(FRAME.w - w, cx - w / 2)), y: Math.max(0, Math.min(FRAME.h - h, cy - h / 2)), w, h };
}
export function data() {
    const pct = (v, of) => Math.round(v / of * 1e5) / 1e3;
    return {
        frame: FRAME, lens: LENS, turn: TURN,
        line: [studio.model.run, ...studio.model.twigs].map((l) => l.map(P)),
        rooms: Object.fromEntries(Object.entries(ROOMS).map(([k, r]) => { const w = windowFor(r); return [k, { at: { label: at(r.label), chip: at(r.chip), area: r.area.map(at), outline: r.outline.map(at) }, outline: r.outline.map(P), area: r.area.map(P), focus: P(r.focus), span: r.span, label: P(r.label), chip: P(r.chip), tag: P(r.tag), close: [pct(w.x, FRAME.w), pct(w.y, FRAME.h), pct(w.w, FRAME.w), pct(w.h, FRAME.h)] }]; })),
    };
}
const whole = { x: 0, y: 0, ...FRAME };
window.hero = {
    studio, ROOMS, whole, data,
    async layers(samples = 320) { for (const n of LAYERS) { log(`layer ${n}`); const c = await studio.render(n, whole, 1800, samples); if (n === 'base') feather(c); await save(`${n}-1800.webp`, await webp(c, 0.86)); await save(`${n}-960.webp`, await webp(shrink(c, 960), 0.84)); } log('layers done'); },
    async rooms(samples = 320) { for (const [k, r] of Object.entries(ROOMS)) { log(`room ${k}`); const c = await studio.render('house', windowFor(r), 1920, samples); await save(`room-${k}-1920.webp`, await webp(c, 0.84)); await save(`room-${k}-1080.webp`, await webp(shrink(c, 1080), 0.82)); } log('rooms done'); },
    async turns(samples = 240) {
        for (let t = TURN.min; t <= TURN.max; t++) {
            log(`turn ${t}`); const c = featherShadow(await studio.render('full', whole, 1800, samples, t), t), n = t - TURN.min;
            await save(`turn-${n}-1280.webp`, await webp(shrink(c, 1280), 0.7)); await save(`turn-${n}-800.webp`, await webp(shrink(c, 800), 0.66));
        }
        log('turns done');
    },
    async json() { await save('hero-shop.json', JSON.stringify(data(), null, 1)); log('json done'); },
    /** Largest and average difference between the stacked layers and one full render (0–255). */
    async check(samples = 40) {
        const full = await studio.render('full', whole, 1000, samples), st = document.createElement('canvas'); st.width = full.width; st.height = full.height; const g = st.getContext('2d');
        for (const n of LAYERS) g.drawImage(await studio.render(n, whole, 1000, samples), 0, 0);
        const on = (c) => { const o = document.createElement('canvas'); o.width = c.width; o.height = c.height; const x = o.getContext('2d'); x.fillStyle = '#f1f2ef'; x.fillRect(0, 0, o.width, o.height); x.drawImage(c, 0, 0); return x.getImageData(0, 0, o.width, o.height).data; };
        const a = on(full), b = on(st); let total = 0, big = 0; for (let i = 0; i < a.length; i += 4) { const d = Math.abs(a[i] - b[i]); total += d; if (d > 24) big++; } document.querySelector('#out').replaceChildren(st, full); return { mean: total / (a.length / 4), over24: big, pixels: a.length / 4 };
    },
};
