// Pure rules for the home "All solutions" panel (resources/js/solutions/solutions.js). Unit tested with node --test.

/** How long each business type "plays" before the next one starts. */
export const PLAY_MS = 3200;

/** The type auto-play moves to next; loops back to the first. */
export function nextIndex(index, count) {
    return count > 0 ? (index + 1) % count : 0;
}

/** ARIA tabs keyboard pattern: arrows move (and wrap), Home/End jump; any other key → null. */
export function keyTarget(key, index, count) {
    if (count <= 0) return null;
    switch (key) {
        case 'ArrowDown':
        case 'ArrowRight':
            return (index + 1) % count;
        case 'ArrowUp':
        case 'ArrowLeft':
            return (index - 1 + count) % count;
        case 'Home':
            return 0;
        case 'End':
            return count - 1;
        default:
            return null;
    }
}
