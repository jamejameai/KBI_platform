/*
 * KBI client runtime. Alpine is provided by Livewire 3 — do not import it.
 * Motion: CSS transitions + Alpine x-transition; no animation library (the home hero's 3D scene loads on demand).
 */
import { chooseMode, shouldPlayBuild, posterDelay, posterLayout, POSTER_TIP_FRAC } from './angkor/motion.js';

document.documentElement.classList.add('js');

const reduceMotion = () => window.matchMedia('(prefers-reduced-motion: reduce)').matches;

/** True when this browser can draw WebGL. The probe context is released straight away. */
const hasWebGL = () => {
    try {
        const probe = document.createElement('canvas');
        const gl = probe.getContext('webgl2') || probe.getContext('webgl');
        gl?.getExtension('WEBGL_lose_context')?.loseContext();
        return !!gl;
    } catch {
        return false;
    }
};

/** The hero build plays once per browser session; storage can be unavailable (private mode). */
const HERO_SEEN_KEY = 'kbi:angkor-built';
const heroSeenThisSession = () => {
    try {
        return sessionStorage.getItem(HERO_SEEN_KEY) === '1';
    } catch {
        return false;
    }
};
const markHeroSeen = () => {
    try {
        sessionStorage.setItem(HERO_SEEN_KEY, '1');
    } catch {
        /* nothing to remember without storage */
    }
};

document.addEventListener('alpine:init', () => {
    const Alpine = window.Alpine;

    // Toasts: polite live region, auto-dismiss after 4s.
    Alpine.store('toasts', {
        items: [],
        push(message, type = 'success') {
            const id = Date.now() + Math.random();
            this.items.push({ id, message, type });
            setTimeout(() => this.dismiss(id), 4000);
        },
        dismiss(id) {
            this.items = this.items.filter((t) => t.id !== id);
        },
    });

    // Scroll reveal for marketing sections (IntersectionObserver, once).
    Alpine.directive('reveal', (el) => {
        el.classList.add('reveal');
        if (reduceMotion() || !('IntersectionObserver' in window)) {
            el.classList.add('is-visible');
            return;
        }
        const io = new IntersectionObserver(
            (entries) => entries.forEach((e) => {
                if (e.isIntersecting) {
                    e.target.classList.add('is-visible');
                    io.unobserve(e.target);
                }
            }),
            { rootMargin: '0px 0px -10% 0px' },
        );
        io.observe(el);
    });

    /*
     * Scroll hold: briefly keeps the page still (wheel, touch and scroll keys) so a moment of motion
     * can be seen. Used sparingly, once per element, and never with reduced motion.
     */
    const scrollHold = (() => {
        let until = 0;
        let timer = 0;
        const coarse = window.matchMedia('(pointer: coarse)');
        const keys = new Set(['ArrowDown', 'ArrowUp', 'PageDown', 'PageUp', ' ', 'Spacebar', 'End', 'Home']);
        const active = () => performance.now() < until;
        const editable = (t) => t && (t.isContentEditable || /^(INPUT|TEXTAREA|SELECT)$/.test(t.tagName));
        let lastInput = 0;
        const stop = (e) => { lastInput = performance.now(); if (active()) e.preventDefault(); };
        window.addEventListener('wheel', stop, { passive: false });
        window.addEventListener('touchmove', stop, { passive: false });
        window.addEventListener('touchend', () => { lastInput = performance.now(); }, { passive: true });
        window.addEventListener('keydown', (e) => {
            if (!keys.has(e.key) || editable(e.target)) return;
            lastInput = performance.now();
            if (active()) e.preventDefault();
        });
        const release = () => { until = 0; clearTimeout(timer); document.documentElement.style.removeProperty('overflow'); };
        return {
            hold(ms, y) {
                if (reduceMotion()) return;
                if (typeof y === 'number') window.scrollTo({ top: y, behavior: 'instant' });
                until = performance.now() + ms;
                if (coarse.matches) document.documentElement.style.overflow = 'hidden';
                clearTimeout(timer);
                timer = setTimeout(release, ms);
            },
            release,
            active,
            // True while the visitor is scrolling by hand (not a link, history restore or script).
            byHand: () => performance.now() - lastInput < 700,
        };
    })();
    window.kbiScrollHold = scrollHold;

    // x-parallax: sets --sp (0 → 1) on the element while it scrolls out of view upwards.
    Alpine.directive('parallax', (el) => {
        if (reduceMotion()) return;
        let queued = false;
        const update = () => {
            queued = false;
            const r = el.getBoundingClientRect();
            el.style.setProperty('--sp', Math.min(1, Math.max(0, -r.top / Math.max(1, r.height))).toFixed(4));
        };
        window.addEventListener('scroll', () => { if (!queued) { queued = true; requestAnimationFrame(update); } }, { passive: true });
        update();
    });

    /*
     * Home hero: 3D Angkor Wat. three.js and the scene load only here, on demand. The still image takes
     * its place when WebGL is missing, Save-Data is on, the scene is not ready within the load budget,
     * loading fails, or the WebGL context is lost.
     */
    Alpine.data('kbiAngkor', () => ({
        scene: null,
        poster: false,
        deadline: 0,
        posterObserver: null,
        async init() {
            const saveData = !!navigator.connection?.saveData;
            if (chooseMode({ webgl: hasWebGL(), saveData, elapsedMs: 0 }) === 'poster') {
                this.showPoster();
                return;
            }
            // The still image is due when the load budget runs out, even if three.js is still downloading.
            this.deadline = setTimeout(() => this.showPoster(), posterDelay(performance.now()));
            try {
                const { mountAngkor } = await import('./angkor/scene.js');
                if (this.poster) return;   // too late: the still image is already showing, so skip building the scene
                this.scene = mountAngkor(this.$refs.stage, {
                    ctas: this.$refs.ctas,
                    hint: this.$refs.hint,
                    playBuild: shouldPlayBuild({ reducedMotion: reduceMotion(), seenThisSession: heroSeenThisSession() }),
                    onContextLost: () => this.showPoster(),
                });
            } catch {
                this.showPoster();
                return;
            }
            clearTimeout(this.deadline);
            if (chooseMode({ webgl: true, saveData: false, elapsedMs: performance.now() }) === 'poster') {
                this.showPoster();
                return;
            }
            markHeroSeen();
        },
        showPoster() {
            clearTimeout(this.deadline);
            this.scene?.dispose();
            this.scene = null;
            if (this.poster) return;
            this.poster = true;
            this.$refs.stage.appendChild(this.$refs.poster.content.cloneNode(true));
            const img = this.$refs.stage.querySelector('.hero-poster img');
            img.addEventListener('load', () => this.layoutPoster());
            this.posterObserver = new ResizeObserver(() => this.layoutPoster());
            this.posterObserver.observe(this.$refs.stage);
            this.layoutPoster();
        },
        /* Place the still image like the 3D: the tower tip just under the buttons, the hero fully covered. */
        layoutPoster() {
            const stage = this.$refs.stage;
            const img = stage.querySelector('.hero-poster img');
            if (!img?.naturalWidth) return;
            const ctas = this.$refs.ctas;
            const textBottom = (this.$refs.copy.offsetTop + ctas.offsetTop + ctas.offsetHeight) / Math.max(1, stage.clientHeight);
            const tall = img.naturalHeight > img.naturalWidth;
            const p = posterLayout({
                width: stage.clientWidth, height: stage.clientHeight, textBottom,
                natWidth: img.naturalWidth, natHeight: img.naturalHeight, tipFrac: tall ? POSTER_TIP_FRAC.tall : POSTER_TIP_FRAC.wide,
            });
            Object.assign(img.style, {   // max-width: the base styles cap images at 100%, which would leave a gap
                inset: 'auto', maxWidth: 'none', left: `${p.left}px`, top: `${p.top}px`, width: `${p.width}px`, height: `${p.height}px`,
            });
        },
        destroy() {
            clearTimeout(this.deadline);
            this.posterObserver?.disconnect();
            this.scene?.dispose();
        },
    }));

    /*
     * Home film: pinned section. While it scrolls in, the film grows to fill the screen; once it is
     * full size the page holds for a moment (first time only) so the introduction is seen. The film
     * starts from the beginning the first time it comes into view. Click/tap toggles playback.
     */
    Alpine.data('kbiFilm', () => ({
        init() {
            const video = this.$refs.video;
            const frame = this.$refs.frame;
            const pin = this.$refs.pin;
            const still = reduceMotion();
            let started = false;
            let held = false;
            this.userPaused = false;

            if (still && video.dataset.still) video.poster = video.dataset.still;
            if ('IntersectionObserver' in window) {
                new IntersectionObserver(([e]) => {
                    if (e.isIntersecting && e.intersectionRatio >= 0.35) {
                        if (!started) { started = true; video.preload = 'auto'; try { video.currentTime = 0; } catch (_) {} }
                        if (!still && !this.userPaused) video.play().catch(() => {});
                    } else if (!e.isIntersecting) {
                        video.pause();
                    }
                }, { threshold: [0, 0.35] }).observe(frame);
            }
            if (still) return;

            let fit = 1;
            let queued = false;
            let lastY = window.scrollY;
            const measure = () => {
                frame.style.setProperty('--s', '1');
                const w = frame.offsetWidth;
                const h = frame.offsetHeight;
                const vw = document.documentElement.clientWidth;
                const vh = window.innerHeight;
                fit = Math.max(1, Math.min((vw - 24) / w, (vh - 24) / h));
                update();
            };
            const ease = (x) => 1 - Math.pow(1 - x, 3);
            const update = () => {
                queued = false;
                const r = pin.getBoundingClientRect();
                const vh = window.innerHeight;
                const p = Math.min(1, Math.max(0, 1 - r.top / vh));
                frame.style.setProperty('--s', (0.82 + (fit - 0.82) * ease(p)).toFixed(4));
                const y = window.scrollY;
                if (!held && y > lastY && scrollHold.byHand() && r.top <= 0 && r.top > -vh * 0.5) {
                    held = true;
                    scrollHold.hold(1800, y + r.top);
                }
                lastY = y;
            };
            window.addEventListener('scroll', () => { if (!queued) { queued = true; requestAnimationFrame(update); } }, { passive: true });
            window.addEventListener('resize', measure);
            measure();
        },
        toggle() {
            const v = this.$refs.video;
            if (v.paused) { this.userPaused = false; v.play().catch(() => {}); } else { this.userPaused = true; v.pause(); }
        },
    }));

    /*
     * Home story: a full-screen pinned scene in four chapters. Scrolling chooses the chapter; each
     * chapter then plays on its own clock (never faster than designed, however fast the scroll).
     * The first time through, the page holds on each chapter until its motion is almost done, and
     * chapters always play in order. Reduced motion: finished states, no holds.
     */
    Alpine.data('kbiStory', () => ({
        active: 0,
        night: false,
        init() {
            const root = this.$el;
            const pin = this.$refs.pin;
            const stage = this.$refs.stage;
            const scene = this.$refs.scene;
            const still = reduceMotion();
            const K = {};
            root.querySelectorAll('[data-k]').forEach((el) => { K[el.dataset.k] = el; });
            const chapters = [...root.querySelectorAll('.sc-ch')];
            const texts = [...root.querySelectorAll('[data-text]')];
            const segs = [...root.querySelectorAll('[data-seg]')];
            const DUR = [4.6, 4.0, 4.2, 4.8];   // seconds of motion per chapter
            const HOLD = 0.88;                  // share of a chapter that must play before moving on (first pass)
            const FADE_OUT = 0.32;
            const FADE_IN = 0.42;
            const seen = [false, false, false, false];
            this.pin = pin;

            const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
            const seg = (p, a, b) => clamp((p - a) / (b - a));
            const lerp = (a, b, k) => a + (b - a) * k;
            const io = (x) => (x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2);
            const out = (x) => 1 - Math.pow(1 - x, 3);
            const expo = (x) => (x >= 1 ? 1 : 1 - Math.pow(2, -10 * x));
            const back = (x) => { const c = 1.5; return 1 + (c + 1) * Math.pow(x - 1, 3) + c * Math.pow(x - 1, 2); };
            const money = (v) => '$' + v.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
            const set = (el, { x = 0, y = 0, s = 1, r = 0, o = 1 } = {}) => {
                if (!el) return;
                el.style.transform = `translate3d(${x.toFixed(1)}px, ${y.toFixed(1)}px, 0) rotate(${r.toFixed(2)}deg) scale(${s.toFixed(4)})`;
                el.style.opacity = o.toFixed(3);
            };
            const text = (el, v) => { if (el && el.textContent !== v) el.textContent = v; };

            const fit = () => scene.style.setProperty('--ss', (stage.clientWidth / 800).toFixed(4));
            new ResizeObserver(fit).observe(stage);
            fit();

            // P[i]: motion progress of chapter i (0–1). vis[i]: how visible chapter i is (0–1).
            const draw = (P, vis) => {
                const g = P.reduce((a, b) => a + b, 0);
                chapters.forEach((c, i) => { c.style.opacity = vis[i].toFixed(3); c.style.visibility = vis[i] > 0.001 ? 'visible' : 'hidden'; });
                texts.forEach((t, i) => {
                    const v = vis[i];
                    t.style.opacity = v.toFixed(3);
                    t.style.transform = `translateY(${((1 - v) * 16).toFixed(1)}px)`;
                    t.style.visibility = v > 0.001 ? 'visible' : 'hidden';
                    t.setAttribute('aria-hidden', v > 0.5 ? 'false' : 'true');
                    if (K['num' + i]) { K['num' + i].style.opacity = v.toFixed(3); K['num' + i].style.transform = `translateY(${((1 - v) * 40).toFixed(1)}px)`; }
                });
                segs.forEach((s, i) => s.style.setProperty('--t', P[i].toFixed(3)));
                K.night.style.opacity = vis[3].toFixed(3);
                const isNight = vis[3] > 0.5;
                if (isNight !== this.night) this.night = isNight;

                // 1 · Ordering ---------------------------------------------------------------
                let p = P[0];
                const tin = out(seg(p, 0, 0.12));
                const tmove = io(seg(p, 0.36, 0.52));
                set(K.tent, { x: -170 * tmove, y: 50 * (1 - tin) - 6 * tmove, s: (0.94 + 0.06 * tin) * (1 - 0.28 * tmove), o: tin * (1 - 0.35 * seg(p, 0.78, 0.9)) });
                const sc = seg(p, 0.12, 0.34);
                K.scan.style.top = `${(8 + 216 * io(sc)).toFixed(1)}px`;
                K.scan.style.opacity = (seg(p, 0.1, 0.14) * (1 - seg(p, 0.32, 0.36))).toFixed(3);
                K.qrglow.style.opacity = Math.sin(Math.PI * seg(p, 0.1, 0.4)).toFixed(3);
                for (let j = 0; j < 3; j++) {
                    const k = expo(seg(p, 0.4 + j * 0.05, 0.56 + j * 0.05));
                    const added = j < 2 ? seg(p, 0.6 + j * 0.06, 0.64 + j * 0.06) : 0;
                    const merge = io(seg(p, 0.74, 0.88));
                    const bump = 1 + 0.05 * Math.sin(Math.PI * added);
                    const toPill = j < 2 ? merge : 0;
                    set(K['prod' + j], {
                        x: 260 * (1 - k) + toPill * (-170),
                        y: 30 * (1 - k) * (j - 1) + toPill * (468 - 142 * j),
                        r: 7 * (1 - k),
                        s: bump * (1 - 0.45 * toPill),
                        o: k * (j < 2 ? 1 - merge : 1 - seg(p, 0.74, 0.82)),
                    });
                    if (K['tick' + j]) K['tick' + j].style.opacity = added.toFixed(3);
                }

                // Shared order pill: appears at the end of chapter 1, flies into the kitchen in chapter 2
                const pin1 = seg(p, 0.8, 0.9);
                const fly = io(seg(P[1], 0.04, 0.26));
                set(K.pill, {
                    x: lerp(0, -143, fly), y: lerp(0, -412, fly),
                    s: lerp(0.9 + 0.1 * back(pin1), 0.5, fly), o: pin1 * (1 - seg(P[1], 0.2, 0.28)) * (P[2] > 0 ? 0 : 1) * Math.max(vis[0], vis[1]),
                });

                // 2 · Kitchen ----------------------------------------------------------------
                p = P[1];
                for (let l = 0; l < 3; l++) { const k = out(seg(p, l * 0.04, 0.16 + l * 0.04)); set(K['lane' + l], { y: 40 * (1 - k), o: k }); }
                const tk = back(seg(p, 0.22, 0.32));
                const mv = io(seg(p, 0.46, 0.72));
                const lift = Math.sin(Math.PI * mv);
                set(K.t49, { x: 245 * mv, y: -12 * lift + 20 * (1 - tk), s: (0.9 + 0.1 * tk) * (1 + 0.05 * lift), r: -2 * lift, o: seg(p, 0.22, 0.28) });
                const shift = io(seg(p, 0.5, 0.72));
                set(K.t48, { y: 176 * shift, o: out(seg(p, 0.06, 0.2)) });
                set(K.t47, { y: 176 * shift, o: out(seg(p, 0.08, 0.22)) * (1 - 0.5 * shift) });
                const ring = seg(p, 0.28, 0.44);
                set(K.bell, { r: 16 * Math.sin(ring * Math.PI * 6) * (1 - ring), o: out(seg(p, 0.04, 0.16)) });
                text(K.cntNew, p >= 0.28 && mv < 0.5 ? '1' : '0');
                text(K.cntPrep, mv >= 0.5 ? '3' : '2');
                text(K.tag49, mv >= 0.5 ? K.tag49.dataset.prep : K.tag49.dataset.new);
                K.timer.style.strokeDashoffset = (1 - seg(p, 0.72, 0.95)).toFixed(3);

                // 3 · Sales & finance ---------------------------------------------------------
                p = P[2];
                const c1 = expo(seg(p, 0, 0.16));
                const c2 = expo(seg(p, 0.06, 0.22));
                const c3 = expo(seg(p, 0.12, 0.28));
                const c4 = expo(seg(p, 0.16, 0.32));
                set(K.big, { y: 50 * (1 - c1), s: 0.96 + 0.04 * c1, o: c1 });
                set(K.chart, { y: 60 * (1 - c2), s: 0.96 + 0.04 * c2, o: c2 });
                set(K.mini0, { y: 60 * (1 - c3), o: c3 });
                set(K.mini1, { y: 60 * (1 - c4), o: c4 });
                const sale = io(seg(p, 0.56, 0.7));
                text(K.sales, money(Math.round((187.5 * out(seg(p, 0.06, 0.36)) + 3.25 * sale) * 100) / 100));
                set(K.up, { y: 10 * (1 - seg(p, 0.6, 0.68)), s: 0.8 + 0.2 * back(seg(p, 0.6, 0.7)), o: seg(p, 0.6, 0.68) });
                K.line.style.strokeDashoffset = (1 - io(seg(p, 0.12, 0.46))).toFixed(3);
                K.line.style.strokeDasharray = '1';
                K.area.style.opacity = seg(p, 0.32, 0.5).toFixed(3);
                K.last.setAttribute('cy', (16.4 + 18 * (1 - sale)).toFixed(1));
                K.last.style.opacity = seg(p, 0.4, 0.46).toFixed(3);
                text(K.profit, money(Math.round((116.3 * out(seg(p, 0.12, 0.42)) + 1.95 * sale) * 100) / 100));
                const used = io(seg(p, 0.66, 0.8));
                K.ring.style.strokeDashoffset = (1 - (0.4 - 0.1 * used) * c4).toFixed(3);
                text(K.left, used >= 0.5 ? '3' : '4');

                // 4 · AI assistant -------------------------------------------------------------
                p = P[3];
                const av = expo(seg(p, 0, 0.14));
                set(K.avatar, { y: 30 * (1 - av), s: 0.7 + 0.3 * av, o: av });
                K.avatarSvg?.setAttribute('data-state', p > 0.28 && p < 0.5 ? 'thinking' : 'idle');
                const qi = out(seg(p, 0.06, 0.12));
                set(K.q, { y: 20 * (1 - qi), o: qi });
                K.qText.style.clipPath = `inset(0 ${(100 - 100 * seg(p, 0.08, 0.28)).toFixed(1)}% 0 0)`;
                const an = expo(seg(p, 0.44, 0.56));
                set(K.answer, { y: 50 * (1 - an), s: 0.96 + 0.04 * an, o: an });
                for (let r = 0; r < 4; r++) { const k = out(seg(p, 0.45 + r * 0.045, 0.55 + r * 0.045)); set(K['row' + r], { x: 24 * (1 - k), o: k }); }
                text(K.net, money(Math.round(1710.95 * out(seg(p, 0.66, 0.88)) * 100) / 100));
            };

            // Chapter clock
            let cur = 0;          // chapter being shown
            let prev = -1;        // chapter fading out
            let switchedAt = performance.now();
            let raf = 0;
            let visible = false;
            const now = () => performance.now() / 1000;
            let t0 = now();
            const progressOf = (i) => {
                if (still) return i <= cur ? 1 : 0;
                if (i < cur) return 1;
                if (i > cur) return 0;
                return clamp((now() - t0) / DUR[i]);
            };
            const anchor = (i) => {
                const top = pin.getBoundingClientRect().top + window.scrollY;
                const span = pin.offsetHeight - window.innerHeight;
                return top + span * ((i + 0.06) / 4);
            };
            const show = (i) => {
                if (i === cur) return;
                prev = cur;
                cur = i;
                this.active = i;
                switchedAt = now();
                t0 = switchedAt + (still ? 0 : FADE_OUT);
                kick();
            };
            const frame = () => {
                raf = 0;
                const n = now();
                const sinceSwitch = n - switchedAt;
                const P = [0, 1, 2, 3].map(progressOf);
                if (prev >= 0) P[prev] = 1; // a chapter fading out keeps its finished state
                const vis = [0, 0, 0, 0];
                const fin = still ? 1 : seg(sinceSwitch, FADE_OUT, FADE_OUT + FADE_IN);
                const fout = still ? 0 : 1 - seg(sinceSwitch, 0, FADE_OUT);
                vis[cur] = prev >= 0 ? fin : 1;
                if (prev >= 0 && prev !== cur) vis[prev] = Math.max(vis[prev], fout);
                if (fout <= 0) prev = -1;
                draw(P, vis);
                if (P[cur] >= HOLD) seen[cur] = true;
                if (visible && (P[cur] < 1 || prev >= 0)) raf = requestAnimationFrame(frame);
            };
            const kick = () => { if (!raf) raf = requestAnimationFrame(frame); };

            // Scroll decides the target chapter; first pass is sequential and holds until motion is done.
            let lastTop = pin.getBoundingClientRect().top;
            let wasPinned = false;
            const onScroll = () => {
                const r = pin.getBoundingClientRect();
                const vh = window.innerHeight;
                const span = Math.max(1, pin.offsetHeight - vh);
                const target = Math.floor(clamp(-r.top / span, 0, 0.9999) * 4);
                const pinned = r.top <= 0 && r.bottom >= vh;
                const cameFromAbove = lastTop > 0;
                const arrived = pinned && !wasPinned;
                lastTop = r.top;
                wasPinned = pinned;

                if (r.top > 0) { if (cur !== 0) show(0); return; }
                // Below the section, or jumped into it (link, restore, scrolling up from below): just follow.
                if (!pinned || !scrollHold.byHand() || (arrived && !(cameFromAbove && target === 0))) { if (target !== cur) show(target); return; }

                if (arrived) {
                    // Scrolled in from above: chapter 1 plays, and the page waits for it.
                    if (progressOf(0) === 0) { t0 = now(); kick(); }
                    const left = DUR[0] * HOLD - (now() - t0);
                    if (!still && !seen[0] && left > 0.25) scrollHold.hold(left * 1000, anchor(0));
                    return;
                }
                if (target > cur) {
                    if (!still && !seen[cur]) {
                        // Not finished: stay on this chapter until its motion has played.
                        const left = Math.max(0.2, DUR[cur] * HOLD - (now() - t0));
                        scrollHold.hold(left * 1000, anchor(cur));
                        return;
                    }
                    const next = !still && !seen[cur + 1] ? cur + 1 : target;
                    show(next);
                    if (!still && !seen[next]) scrollHold.hold((FADE_OUT + DUR[next] * HOLD) * 1000, next !== target ? anchor(next) : undefined);
                } else if (target < cur) {
                    show(target);
                }
            };
            window.addEventListener('scroll', onScroll, { passive: true });
            window.addEventListener('resize', () => { fit(); kick(); });
            new IntersectionObserver(([e]) => { visible = e.isIntersecting; if (visible) kick(); }).observe(root);
            // Initial paint: chapter 1 waiting at its first frame.
            t0 = now() + 3600;
            draw([0, 0, 0, 0], [1, 0, 0, 0]);
            const io0 = new IntersectionObserver(([e]) => {
                if (e.isIntersecting && cur === 0 && progressOf(0) === 0) { t0 = now() + 0.15; kick(); }
            }, { threshold: 0.6 });
            io0.observe(stage);
            this.show = show;
            this.seen = seen;
        },
        go(i) {
            const pin = this.pin;
            const top = pin.getBoundingClientRect().top + window.scrollY;
            const span = pin.offsetHeight - window.innerHeight;
            for (let k = 0; k < i; k++) this.seen[k] = true;
            this.show(i);
            window.scrollTo({ top: top + span * ((i + 0.3) / 4), behavior: 'instant' });
        },
    }));

    /* Site navigation: floating bar after scrolling, hides while reading down, hover pill on links. */
    Alpine.data('kbiNav', () => ({
        open: false,
        scrolled: false,
        hidden: false,
        pill: { x: 0, w: 0, o: 0 },
        init() {
            let last = window.scrollY;
            let queued = false;
            const update = () => {
                queued = false;
                const y = window.scrollY;
                this.scrolled = y > 8;
                if (!this.open) {
                    if (y > last + 6 && y > 200) this.hidden = true;
                    else if (y < last - 6 || y < 200) this.hidden = false;
                }
                last = y;
            };
            window.addEventListener('scroll', () => { if (!queued) { queued = true; requestAnimationFrame(update); } }, { passive: true });
            this.$el.addEventListener('focusin', () => { this.hidden = false; });
            this.$watch('open', (v) => {
                document.documentElement.style.overflow = v ? 'hidden' : '';
                if (v) this.hidden = false;
            });
            window.matchMedia('(min-width: 1024px)').addEventListener('change', (e) => { if (e.matches) this.open = false; });
            update();
        },
        hover(el) {
            const r = el.getBoundingClientRect();
            const p = this.$refs.links.getBoundingClientRect();
            this.pill = { x: r.left - p.left, w: r.width, o: 1 };
        },
    }));

    // Short two-tone chime for new kitchen orders (requires a user gesture first).
    Alpine.store('chime', {
        enabled: false,
        ctx: null,
        enable() {
            this.ctx ??= new (window.AudioContext || window.webkitAudioContext)();
            this.enabled = true;
            this.play();
        },
        play() {
            if (!this.enabled || !this.ctx) return;
            const now = this.ctx.currentTime;
            [880, 1320].forEach((f, i) => {
                const o = this.ctx.createOscillator();
                const g = this.ctx.createGain();
                o.frequency.value = f;
                g.gain.setValueAtTime(0.0001, now + i * 0.18);
                g.gain.exponentialRampToValueAtTime(0.25, now + i * 0.18 + 0.02);
                g.gain.exponentialRampToValueAtTime(0.0001, now + i * 0.18 + 0.16);
                o.connect(g).connect(this.ctx.destination);
                o.start(now + i * 0.18);
                o.stop(now + i * 0.18 + 0.2);
            });
        },
    });
});

// Livewire → toast bridge.
document.addEventListener('livewire:init', () => {
    window.Livewire.on('toast', (payload) => {
        const p = Array.isArray(payload) ? payload[0] : payload;
        window.Alpine.store('toasts').push(p.message, p.type ?? 'success');
    });
});

/*
 * Realtime is optional and loaded on demand (kitchen/orders only), so public
 * pages never download the websocket client. Screens always fall back to
 * polling, which also recovers anything missed while disconnected.
 */
window.kbiRealtime = async () => {
    const key = import.meta.env.VITE_REVERB_APP_KEY;
    if (!key) return null;
    if (window.Echo) return window.Echo;
    const [{ default: Echo }, { default: Pusher }] = await Promise.all([import('laravel-echo'), import('pusher-js')]);
    window.Pusher = Pusher;
    window.Echo = new Echo({
        broadcaster: 'reverb',
        key,
        wsHost: import.meta.env.VITE_REVERB_HOST,
        wsPort: import.meta.env.VITE_REVERB_PORT ?? 80,
        wssPort: import.meta.env.VITE_REVERB_PORT ?? 443,
        forceTLS: (import.meta.env.VITE_REVERB_SCHEME ?? 'https') === 'https',
        enabledTransports: ['ws', 'wss'],
    });
    return window.Echo;
};
