// Sample ledger rules for the homepage "Try it" demo. Unit tested.
import { parseAmount } from './money.js';

/** Longest description a visitor can add. */
export const MAX_DESC = 40;

/** Money in (sales), money out (expenses) and the difference, in cents. */
export function ledgerTotals(rows) {
    let inCents = 0, outCents = 0;
    for (const row of rows) {
        if (row.kind === 'sale') inCents += row.cents;
        else outCents += row.cents;
    }
    return { inCents, outCents, diffCents: inCents - outCents };
}

/** Checks a new entry: a description (1–MAX_DESC characters) and an amount above zero. */
export function validateEntry({ desc, amount }) {
    const clean = String(desc ?? '').trim().replace(/\s+/g, ' ');
    if (!clean || clean.length > MAX_DESC) return { ok: false, error: 'desc', desc: clean, cents: null };
    const cents = parseAmount(amount);
    if (cents === null) return { ok: false, error: 'amount', desc: clean, cents: null };
    return { ok: true, error: null, desc: clean, cents };
}
