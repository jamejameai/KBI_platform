/**
 * Decides whether a click on a link should open the log-in / sign-up pop-up instead of leaving the page.
 * Pure (no DOM) so it can be unit-tested.
 *
 * @param {{button:number, metaKey:boolean, ctrlKey:boolean, shiftKey:boolean, altKey:boolean, defaultPrevented:boolean}} event
 * @param {{href:string, target:string, download:boolean, optOut:boolean}|null} link
 * @param {string} pageUrl  current page URL (base for relative links and the same-origin check)
 * @param {{login:string, register:string}} paths
 * @returns {{view:'login'|'register', type:string|null, plan:string|null}|null}
 */
export function authLinkTarget(event, link, pageUrl, paths) {
    if (!link || event.defaultPrevented || event.button !== 0) return null;
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return null;
    if ((link.target && link.target !== '_self') || link.download || link.optOut) return null;

    let url;
    try {
        url = new URL(link.href, pageUrl);
    } catch {
        return null;
    }
    if (url.origin !== new URL(pageUrl).origin) return null;

    const path = url.pathname.replace(/\/+$/, '') || '/';
    const view = path === paths.login ? 'login' : path === paths.register ? 'register' : null;
    if (!view) return null;

    return { view, type: url.searchParams.get('type'), plan: url.searchParams.get('plan') };
}
