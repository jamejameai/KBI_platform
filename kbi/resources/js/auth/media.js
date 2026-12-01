/*
 * Video panel of the log-in / sign-up card (views/components/auth/media.blade.php).
 * The slide named by the panel's data-active (set by Livewire per step, or by the page, e.g. when a business type is
 * tapped) cross-fades in with its caption and plays from the start;
 * it plays once, holds on the result, then softly restarts. Clips only load and play while the panel is on screen
 * (the pop-up hides it with display:none). Reduced motion or Save-Data: no playback, the still of the result shows.
 */
const HOLD_MS = 2600;   // pause on the last frame before the clip restarts
const DIM_MS = 320;     // matches .auth-slide video.is-dim transition
const FADE_MS = 700;    // matches .auth-slide opacity transition
const SETTLE_MS = 160;  // must stay on screen this long before loading (skips views that are only fading out)

document.addEventListener('alpine:init', () => {
    window.Alpine.data('kbiAuthMedia', () => {
        let cleanup = () => {};
        return {
            init() { cleanup = mountAuthMedia(this.$el); },
            destroy() { cleanup(); },
        };
    });
});

function mountAuthMedia(root) {
    const slides = [...root.querySelectorAll('.auth-slide')];
    const videos = slides.map((s) => s.querySelector('video'));
    const captions = [...root.querySelectorAll('.auth-caption')];
    const stillOnly = window.matchMedia('(prefers-reduced-motion: reduce)').matches || navigator.connection?.saveData === true;
    const timers = new Map();
    let visible = false;

    const later = (video, fn, ms) => {
        clearTimeout(timers.get(video));
        timers.set(video, setTimeout(fn, ms));
    };
    const activeIndex = () => Math.min(Math.max(Number(root.dataset.active) || 0, 0), slides.length - 1);
    const isCurrent = (video) => visible && videos[activeIndex()] === video;

    const play = (video) => {
        clearTimeout(timers.get(video));
        video.muted = true;
        if (video.preload !== 'auto') video.preload = 'auto';
        video.play()?.catch(() => {});   // autoplay refused: the poster (first frame) stays
    };
    const stop = (video) => {
        video.pause();
        // Rewind once it has faded out, so it starts from the beginning next time.
        later(video, () => { if (!isCurrent(video) && video.readyState > 0) video.currentTime = 0; }, FADE_MS);
    };

    // Posters load only once their slide is shown, so unused clips cost nothing.
    const showPoster = (video) => {
        const src = stillOnly ? video.dataset.still : video.dataset.poster;
        if (src && video.getAttribute('poster') !== src) video.setAttribute('poster', src);
    };

    videos.forEach((video) => {
        if (stillOnly) return;
        video.addEventListener('ended', () => later(video, () => {
            if (!isCurrent(video)) return;
            video.classList.add('is-dim');
            later(video, () => {
                video.currentTime = 0;
                video.classList.remove('is-dim');
                if (isCurrent(video)) play(video);
            }, DIM_MS);
        }, HOLD_MS));
    });

    const sync = () => {
        const active = activeIndex();
        slides.forEach((s, i) => s.classList.toggle('is-active', i === active));
        captions.forEach((c, i) => c.classList.toggle('is-active', i === active));
        if (visible) showPoster(videos[active]);
        if (stillOnly) return;
        videos.forEach((video, i) => (i === active && visible ? play(video) : stop(video)));
    };

    let settle = 0;
    const io = new IntersectionObserver((entries) => {
        const onScreen = entries.some((e) => e.isIntersecting);
        clearTimeout(settle);
        if (!onScreen) {
            visible = false;
            sync();
            return;
        }
        settle = setTimeout(() => { visible = true; sync(); }, SETTLE_MS);
    });
    io.observe(root);
    const mo = new MutationObserver(sync);
    mo.observe(root, { attributes: true, attributeFilter: ['data-active'] });
    sync();

    return () => {
        io.disconnect();
        mo.disconnect();
        clearTimeout(settle);
        timers.forEach((t) => clearTimeout(t));
        videos.forEach((v) => v.pause());
    };
}
