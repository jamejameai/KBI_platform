/*
 * Hero "See it work" choreography timing and video source helpers — pure functions, unit-tested.
 * Keeps the 3D shophouse disassembly step-by-step, crisp, and cleanly synced with the video review.
 */

/** Architectural top-to-bottom break order when opening the video review. */
export const BREAK_ORDER = ['ai', 'roof', 'second', 'first', 'ground', 'street', 'base'];

/** Timing constants (ms): brisk and fluid — never sluggish, never jarring. */
export const REVIEW_TIMING = {
    TURN_RESET_MS: 240,        // if visitor turned the shop, glide back to 0° before peeling layers
    REVEAL_AT_MS: 780,         // reveal clean video display right as the last cafe layers clear
    CLOSE_VIDEO_MS: 260,       // fade video out before floors glide back together
    REASSEMBLE_MS: 780,        // total reverse reassembly duration before returning to rest
};

/** Picks the right MP4 fallback size for the viewport width (WebM is tried first when supported). */
export function pickVideoTier(viewportWidth) {
    return viewportWidth < 960 ? '720' : '1080';
}
