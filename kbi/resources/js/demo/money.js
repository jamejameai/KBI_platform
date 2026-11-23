// Money for the homepage "Try it" demos. Amounts are whole cents so totals never drift. Unit tested.

const usd = new Intl.NumberFormat('en-US', { style: 'currency', currency: 'USD' });

/** The biggest amount a visitor can type into the sample ledger: $1,000,000. */
export const MAX_CENTS = 100_000_000;

/** "$5,240.25"; negatives use a true minus sign ("−$12.50"); `sign` adds "+" to positive amounts. */
export function formatMoney(cents, { sign = false } = {}) {
    const text = usd.format(Math.abs(cents) / 100);
    if (cents < 0) return `−${text}`;
    return sign && cents > 0 ? `+${text}` : text;
}

/** What a visitor typed ("12", "$1,250.50") as cents, or null when it is not an amount above zero. */
export function parseAmount(raw) {
    const text = String(raw ?? '').trim().replace(/[$,\s]/g, '');
    if (!/^(\d+\.?\d*|\.\d+)$/.test(text)) return null;
    const cents = Math.round(parseFloat(text) * 100);
    return cents > 0 && cents <= MAX_CENTS ? cents : null;
}
