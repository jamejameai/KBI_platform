// Sample QR-menu cart for the homepage "Try it" demo. Carts are plain { itemId: quantity } objects. Unit tested.

/** Most of one item a guest can add in the sample. */
export const MAX_QTY = 9;

export function addItem(cart, id) {
    return { ...cart, [id]: Math.min(MAX_QTY, (cart[id] ?? 0) + 1) };
}

export function removeItem(cart, id) {
    const next = { ...cart };
    const qty = (next[id] ?? 0) - 1;
    if (qty > 0) next[id] = qty;
    else delete next[id];
    return next;
}

/** Item count and total in cents; `items` is a list of { id, cents }. */
export function cartSummary(cart, items) {
    let count = 0, totalCents = 0;
    for (const item of items) {
        const qty = cart[item.id] ?? 0;
        count += qty;
        totalCents += qty * item.cents;
    }
    return { count, totalCents };
}
