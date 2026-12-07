/*
 * Home hero camera maths: pure functions, unit-tested with `node --test`.
 * The house is a flat picture, so "walking up to a room" is one scale and one move (transform-origin 0 0).
 */

/** Below this width the house sits under the text instead of beside it (same breakpoint as hero.css). */
export const STACKED_BELOW = 960;
/** A phone on its side: too short to show the text and a room under it, so the room goes beside the text. */
export const SHORT_VIEW = 500;

const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));
const round = (v) => Math.round(v * 1000) / 1000;

/** Where a room should end up inside the hero, in px: beside the text on wide screens, under it on narrow ones. */
export function viewTarget({ width, height, viewHeight = Infinity, houseTop, houseHeight }) {
    if (width < STACKED_BELOW && viewHeight <= SHORT_VIEW && width > viewHeight) {
        return { cx: width * 0.67, cy: viewHeight * 0.56, w: width * 0.6, h: viewHeight * 0.8 };
    }
    return width < STACKED_BELOW
        ? { cx: width * 0.5, cy: houseTop + houseHeight * 0.5, w: width * 0.98, h: houseHeight * 0.9 }
        : { cx: width * 0.67, cy: height * 0.53, w: width * 0.6, h: height * 0.82 };
}

/**
 * @param house  {x, y, w} of the resting house inside the hero, px
 * @param room   focus: [x, y] in percent of the picture; span: width to show, in frame units
 * @param frame  {w, h} of the picture in frame units
 */
export function cameraFor({ house, room, frame, target }) {
    const unit = house.w / frame.w;
    const scale = clamp(Math.min(target.w / (room.span * unit), target.h / (room.span * 0.62 * unit)), 1.2, 4);
    const fx = (room.focus[0] / 100) * frame.w * unit;
    const fy = (room.focus[1] / 100) * frame.h * unit;
    return { scale: round(scale), x: round(target.cx - house.x - fx * scale), y: round(target.cy - house.y - fy * scale) };
}

/** Looking around inside: keep some part of the shop in the middle of the view. All in px; the picture is frame.h / frame.w as tall as wide. */
export function keepInView({ x, y, scale }, { house, frame, target }) {
    const w = house.w * scale;
    const h = (w * frame.h) / frame.w;
    return {
        scale,
        x: clamp(x, target.cx - house.x - w * 0.86, target.cx - house.x - w * 0.12),
        y: clamp(y, target.cy - house.y - h * 0.9, target.cy - house.y - h * 0.06),
    };
}

/**
 * The tags of the other places: where they belong, or at the edge of the view when that is off screen, never on top of each other.
 * @param tags   [{x, y, w, h}] wanted centre and size, px
 * @param area   {left, top, right, bottom} the part of the hero that may hold tags
 * @param taken  [{x, y, w, h}] things to keep clear
 * @returns [{x, y}] centres, in the same order
 */
export function dockTags(tags, area, taken = [], gap = 8) {
    const placed = [...taken], out = [], middle = (area.top + area.bottom) / 2;
    // Furthest up or down first, so a stack of docked tags reads like the building.
    const furthest = tags.map((_, i) => i).sort((a, b) => Math.abs(tags[b].y - middle) - Math.abs(tags[a].y - middle));
    for (const i of furthest) {
        const { x, y, w, h } = tags[i];
        const tag = { x: clamp(x, area.left + w / 2, area.right - w / 2), y: clamp(y, area.top + h / 2, area.bottom - h / 2), w, h };
        const inwards = tag.y > middle ? -1 : 1;
        const hits = () => placed.some((o) => Math.abs(o.x - tag.x) < (o.w + w) / 2 + gap && Math.abs(o.y - tag.y) < (o.h + h) / 2 + gap);
        for (let n = 0; n < 40 && hits(); n++) tag.y += inwards * 12;
        placed.push(tag);
        out[i] = { x: tag.x, y: tag.y };
    }
    return out;
}

/** Next or previous room, wrapping round. */
export function step(order, current, by) {
    const i = order.indexOf(current);
    return order[(i + by + order.length) % order.length];
}

/**
 * Centers the whole 3D shophouse inside the hero viewport with a gentle focus zoom
 * before its layers step apart. Keeps the full structure comfortably inside the frame.
 */
export function focusCenterFor({ width, height, viewHeight = Infinity, house, frame }) {
    const h = (house.w * frame.h) / frame.w;
    const visH = Math.min(height, viewHeight);
    const scale = width < STACKED_BELOW ? 1.02 : 1.05;
    const cx = width * 0.5;
    const cy = width < STACKED_BELOW ? house.y + h * 0.5 : visH * 0.52;
    return {
        scale: round(scale),
        x: round(cx - house.x - (house.w * scale) * 0.5),
        y: round(cy - house.y - (h * scale) * 0.5),
    };
}
