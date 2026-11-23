/*
 * Hero motion maths — pure functions, no three.js, so they can be unit-tested with `node --test`.
 * Units: seconds, metres, degrees for field of view. +X is east, +Z is south; the temple faces west.
 */

/** Length of the opening, start to rest (s). */
export const T_END = 5.6;
/** The 3D scene must be ready this soon after navigation starts, or the still image is shown (ms). */
export const LOAD_BUDGET_MS = 2500;
/** Camera end position: the west edge of the north reflecting pool (m). */
export const FINAL = { x: -254, y: 2.4, z: -66 };
/** z of the temple's centre line the camera looks along (m). */
export const CENTER_Z = 4;
/** Height of the central tower's tip (m). */
export const TOWER_TIP = 65;
/** Where the tower tip sits in the still images (fraction of their height). Re-measure if they are re-rendered. */
export const POSTER_TIP_FRAC = { wide: 0.4537, tall: 0.4797 };

const clamp01 = (v) => Math.min(1, Math.max(0, v));
const lerp = (a, b, k) => a + (b - a) * k;
const easeInOutSine = (k) => 0.5 - 0.5 * Math.cos(Math.PI * k);
const easeInOutCubic = (k) => (k < 0.5 ? 4 * k * k * k : 1 - Math.pow(-2 * k + 2, 3) / 2);
const deg = (rad) => (rad * 180) / Math.PI;

const FINAL_ANGLE = Math.atan2(FINAL.z - CENTER_Z, FINAL.x);
const FINAL_DIST = Math.hypot(FINAL.x, FINAL.z - CENTER_Z);

/** Height of the build front: stone below it is laid, course by course (m). */
export function buildFront(t) {
    return lerp(13.5, 71, easeInOutSine(clamp01((t - 0.15) / 4.7)));
}

/** Dawn (0) to sunrise (1). */
export function sunrise(t) {
    return easeInOutCubic(clamp01((t - 0.8) / 4.6));
}

/** Camera position during the opening: a slow push in, on a slight arc, settling on FINAL. */
export function heroPose(t) {
    const e = Math.pow(1 - clamp01(t / T_END), 3);
    const angle = FINAL_ANGLE + 0.12 * e;
    const dist = FINAL_DIST + 42 * e;
    return { x: Math.cos(angle) * dist, y: FINAL.y + 5 * e, z: CENTER_Z + Math.sin(angle) * dist };
}

/**
 * Level "architect's lens": the camera looks straight ahead and the picture is shifted down so the
 * central tower's tip sits just under the buttons and the horizon sits low.
 * Render with a full frame of `fullHeight` (fov in degrees) and show its top `height` pixels.
 */
export function framing({ height, textBottom, camY, dist }) {
    const topFrac = tipLine(textBottom);
    const horizonFrac = topFrac + (1 - topFrac) * 0.62;
    const focal = ((horizonFrac - topFrac) * height) / ((TOWER_TIP - camY) / dist);
    return {
        fov: deg(2 * Math.atan((horizonFrac * height) / focal)),
        fullHeight: 2 * horizonFrac * height,
        topFrac,
        horizonFrac,
    };
}

/** Where the central tower's tip goes, as a fraction of the hero height: just under the buttons. */
function tipLine(textBottom) {
    return Math.min(0.74, textBottom + 0.045);
}

/**
 * Still image placement (px): scaled and shifted so the tower tip (at `tipFrac` of the image height)
 * lands on the same line as in 3D, while the image still covers the whole hero.
 */
export function posterLayout({ width, height, textBottom, natWidth, natHeight, tipFrac }) {
    const target = tipLine(textBottom) * height;
    const tip = tipFrac * natHeight;
    const scale = Math.max(width / natWidth, height / natHeight, target / tip, (height - target) / (natHeight - tip));
    const w = natWidth * scale, h = natHeight * scale;
    return { left: (width - w) / 2, top: target - tip * scale, width: w, height: h };
}

/** Milliseconds left before the still image must show (counted from navigation start). */
export function posterDelay(nowMs) {
    return Math.max(0, LOAD_BUDGET_MS - nowMs);
}

/** A finger on the temple turns it only once it clearly moves sideways; otherwise the page scrolls. */
export function touchIntent(dx, dy) {
    if (Math.hypot(dx, dy) < 8) return 'pending';
    return Math.abs(dx) > Math.abs(dy) ? 'orbit' : 'scroll';
}

/** Field of view while looking around: about 58° across, within 30–75° vertically. */
export function orbitFov(aspect) {
    const v = deg(2 * Math.atan(Math.tan((29 * Math.PI) / 180) / aspect));
    return Math.min(75, Math.max(30, v));
}

export function createOrbit() {
    return { yaw: 0, pitch: 0, g: 0, dragging: false, releasedAt: -1e9 };
}

/** Drag to look around: blend in while dragging; after release hold 1.6 s, then glide home. */
export function stepOrbit(orbit, dtSeconds, nowMs) {
    if (orbit.dragging) {
        orbit.g = Math.min(1, orbit.g + dtSeconds / 0.45);
        return;
    }
    if (nowMs - orbit.releasedAt < 1600) return;
    const s = 1 - Math.exp(-dtSeconds * 3.2);
    orbit.yaw += -orbit.yaw * s;
    orbit.pitch += -orbit.pitch * s;
    if (Math.abs(orbit.yaw) < 0.25 && Math.abs(orbit.pitch) < 0.08) {
        orbit.g = Math.max(0, orbit.g - dtSeconds / 0.6);
    }
}

/** Rendering budget: phones and small screens get a lighter scene. */
export function quality({ coarse, width }) {
    return coarse || width < 768
        ? { dpr: 1.5, shadow: 2048, reflect: 0.5, trees: 380 }
        : { dpr: 2, shadow: 4096, reflect: 0.6, trees: 760 };
}

/** 3D when the device can and the scene arrived in time; otherwise the still image. */
export function chooseMode({ webgl, saveData, elapsedMs }) {
    return !webgl || saveData || elapsedMs > LOAD_BUDGET_MS ? 'poster' : '3d';
}

/** The build plays once per browser session, and never with reduced motion. */
export function shouldPlayBuild({ reducedMotion, seenThisSession }) {
    return !reducedMotion && !seenThisSession;
}
