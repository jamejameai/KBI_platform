// Pure timing helpers for JJ · ជេជេ, the talking KBI AI on the homepage.
// No DOM here so they run under `node --test`; resources/js/jj/jj.js drives the SVG.

/** Thinking pose is always shown at least this long, so fast answers still read as considered. */
export const MIN_THINK_MS = 450;
/** How long JJ holds the smile after finishing an answer before going back to idle. */
export const SMILE_MS = 800;

const KHMER = /[ក-៿]/;

export function isKhmer(text) {
    return KHMER.test(text ?? '');
}

/** The language most of the text is written in ('km' or 'en'), for the answer's lang attribute. */
export function answerLang(text) {
    const source = text ?? '';
    const khmer = (source.match(/[ក-៿]/g) ?? []).length;
    const latin = (source.match(/[A-Za-z]/g) ?? []).length;
    return khmer > latin ? 'km' : 'en';
}

/** Speaking pace in characters per second — Khmer clusters read slower than Latin letters. */
export function charsPerSecond(text) {
    return isKhmer(text) ? 17 : 26;
}

/** Mouth shape for one character: rest, A (open), E (wide), O (round) or M (closed). */
export function visemeFor(ch) {
    if (!ch || /\s/.test(ch)) return 'rest';
    const c = ch.toLowerCase();
    if (c === 'a') return 'A';
    if ('eiy'.includes(c)) return 'E';
    if ('ouw'.includes(c)) return 'O';
    if ('mbp'.includes(c)) return 'M';
    if (KHMER.test(ch)) return ['A', 'E', 'O', 'M', 'A'][ch.charCodeAt(0) % 5];
    if (/[0-9$]/.test(ch)) return 'E';
    return 'A';
}

/** A word JJ emphasises (brows up): money, prices or counts, in Latin or Khmer digits. */
export function isNumberWord(word) {
    return /[$៛0-9០-៩]/.test(word);
}

/** Splits on whitespace, keeping each word's character offset so the reveal can follow the speaking position. */
export function wordStarts(text) {
    const source = text ?? '';
    const words = [];
    for (const match of source.matchAll(/\S+/g)) {
        words.push({ text: match[0], start: match.index, isNumber: isNumberWord(match[0]) });
    }
    return { words, length: source.length };
}

/** How many words have been reached once speech is at character `pos`. */
export function revealedCount(words, pos) {
    let count = 0;
    while (count < words.length && words[count].start <= pos) count++;
    return count;
}

/** Milliseconds still to wait so the thinking pose lasts MIN_THINK_MS. */
export function thinkRemaining(startedMs, nowMs) {
    return Math.max(0, MIN_THINK_MS - (nowMs - startedMs));
}
