/*
 * Home "Solutions": "All solutions" opens an in-page panel instead of another page (views/site/home.blade.php).
 * Every business type plays in turn like a short video — its hairline fills, the tools KBI switches on
 * for it slide on in a wave — then the next type plays. Hover or keyboard focus pauses; choosing a type
 * yourself stops auto-play. Plays only while open and on screen; reduced motion never auto-plays.
 */
import { PLAY_MS, nextIndex, keyTarget } from './motion.js';

const prefersReducedMotion = () => window.matchMedia('(prefers-reduced-motion: reduce)').matches;

document.addEventListener('alpine:init', () => {
    window.Alpine.data('kbiSolutions', () => {
        let cleanup = () => {};
        return {
            init() { cleanup = mountSolutions(this.$el); },
            destroy() { cleanup(); },
        };
    });
});

// Elements are found by class, not x-ref: the toggle sits inside the heading's own x-data (x-reveal),
// whose refs the section component cannot see.
function mountSolutions(root) {
    const $ = (selector) => root.querySelector(selector);
    const toggle = $('.sol-toggle'), drawer = $('.sol-drawer'), tablist = $('.sol-types'), setup = $('.sol-setup');
    if (!toggle || !drawer || !tablist || !setup) return () => {};
    const typeName = $('.sol-setup-head b'), start = $('.sol-start');
    const tabs = [...tablist.querySelectorAll('[role="tab"]')];
    const mods = [...setup.querySelectorAll('.sol-mod')];
    const still = prefersReducedMotion();
    let open = false, index = 0, manual = still, visible = false, hovering = false, focused = false;
    let timer = 0, startedAt = 0, remaining = PLAY_MS;

    root.style.setProperty('--sol-play', `${PLAY_MS}ms`);
    drawer.inert = true;

    const playing = () => open && !manual && visible && !hovering && !focused && !document.hidden;

    function select(next, { focus = false } = {}) {
        index = next;
        const tab = tabs[index];
        tabs.forEach((t, i) => {
            t.setAttribute('aria-selected', String(i === index));
            t.tabIndex = i === index ? 0 : -1;
        });
        setup.setAttribute('aria-labelledby', tab.id);
        typeName.textContent = tab.dataset.name;
        const caps = JSON.parse(tab.dataset.caps || '[]');
        mods.forEach((li) => {
            const on = caps.includes(li.dataset.cap);
            li.classList.toggle('is-on', on);
            li.querySelector('[data-state]').textContent = on ? setup.dataset.on : setup.dataset.off;
        });
        start.href = `${start.dataset.href}?type=${encodeURIComponent(tab.dataset.key)}`;
        keepTabInView(tab);
        if (focus) tab.focus();
        remaining = PLAY_MS;
        schedule();
    }

    /** Phones show the types as a horizontal row: scroll the row itself, never the page. */
    function keepTabInView(tab) {
        if (tablist.scrollWidth <= tablist.clientWidth) return;
        const left = tab.offsetLeft - (tablist.clientWidth - tab.offsetWidth) / 2;
        tablist.scrollTo({ left: Math.max(0, left), behavior: still ? 'auto' : 'smooth' });
    }

    /**
     * One timer drives the play. The active tab's hairline is a CSS animation of the same length: it runs
     * while auto-play is on (.sol-autoplay) and pauses with .is-playing, so both stay in step.
     */
    function schedule() {
        clearTimeout(timer);
        root.classList.toggle('sol-autoplay', open && !manual);
        root.classList.toggle('is-playing', playing());
        if (!playing()) return;
        startedAt = performance.now();
        timer = setTimeout(() => select(nextIndex(index, tabs.length)), remaining);
    }

    function pause() {
        if (root.classList.contains('is-playing')) remaining = Math.max(0, remaining - (performance.now() - startedAt));
        schedule();
    }

    function takeControl() {
        manual = true;
        schedule();
    }

    function setOpen(next) {
        open = next;
        toggle.setAttribute('aria-expanded', String(open));
        root.classList.toggle('sol-open', open);
        drawer.inert = !open;
        if (open) remaining = PLAY_MS;
        schedule();
    }

    const onToggle = () => setOpen(!open);
    const onTabClick = (e) => {
        const tab = e.target.closest('[role="tab"]');
        if (!tab) return;
        takeControl();
        select(tabs.indexOf(tab));
    };
    const onKey = (e) => {
        const target = keyTarget(e.key, index, tabs.length);
        if (target === null) return;
        e.preventDefault();
        takeControl();
        select(target, { focus: true });
    };
    const onEnter = () => { hovering = true; pause(); };
    const onLeave = () => { hovering = false; schedule(); };
    const onFocusIn = () => { focused = true; pause(); };
    const onFocusOut = (e) => { if (!drawer.contains(e.relatedTarget)) { focused = false; schedule(); } };
    const onVisibility = () => (document.hidden ? pause() : schedule());

    const observer = new IntersectionObserver(([entry]) => {
        visible = entry.isIntersecting;
        visible ? schedule() : pause();
    }, { threshold: 0.25 });
    observer.observe(drawer);

    toggle.addEventListener('click', onToggle);
    tablist.addEventListener('click', onTabClick);
    tablist.addEventListener('keydown', onKey);
    drawer.addEventListener('pointerenter', onEnter);
    drawer.addEventListener('pointerleave', onLeave);
    drawer.addEventListener('focusin', onFocusIn);
    drawer.addEventListener('focusout', onFocusOut);
    document.addEventListener('visibilitychange', onVisibility);

    return () => {
        clearTimeout(timer);
        observer.disconnect();
        toggle.removeEventListener('click', onToggle);
        tablist.removeEventListener('click', onTabClick);
        tablist.removeEventListener('keydown', onKey);
        drawer.removeEventListener('pointerenter', onEnter);
        drawer.removeEventListener('pointerleave', onLeave);
        drawer.removeEventListener('focusin', onFocusIn);
        drawer.removeEventListener('focusout', onFocusOut);
        document.removeEventListener('visibilitychange', onVisibility);
    };
}
