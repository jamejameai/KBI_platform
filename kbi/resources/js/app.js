/*
 * KBI client runtime. Alpine is provided by Livewire 3 — do not import it.
 * Motion: CSS transitions + Alpine x-transition; no animation library (the home hero's 3D scene loads on demand).
 */
import { chooseMode, shouldPlayBuild, posterDelay, posterLayout, POSTER_TIP_FRAC } from './angkor/motion.js';
import {
    blockProgress, blockDepth, phoneState, kitchenState, dashboardState, aiState,
    threadState, smoothValue, isSettled, splitGraphemes, formatMoney,
} from './story/motion.js';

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
     * Home "See it work" real-scroll motion story.
     * No pinning and no scroll locking: every animation is a pure, reversible function of scroll
     * position, smoothed toward its scroll target (k = 1 - e^(-12*dt)). rAF runs only while the
     * section is visible and values are still moving, with zero layout reads inside the write loop.
     */
    Alpine.data('kbiSeeItWork', () => ({
        init() {
            const root = this.$el;
            const stepsWrap = this.$refs.steps;
            const track = this.$refs.track;
            const trackFill = this.$refs.trackFill;
            const chip = this.$refs.chip;
            const chipText = this.$refs.chipText;
            const chipLabels = JSON.parse(chip.dataset.labels || '{}');

            const stepEls = [...root.querySelectorAll('[data-step]')];
            const copyEls = [...root.querySelectorAll('[data-copy]')];
            const deviceEls = [...root.querySelectorAll('[data-device]')];
            const nodeEls = [...root.querySelectorAll('[data-node]')];
            const scaleBoxes = [...root.querySelectorAll('[data-native-w]')];

            const K = {};
            root.querySelectorAll('[data-k]').forEach((el) => { K[el.dataset.k] = el; });

            const aiFull = K.aiQuestionText?.dataset.full || '';
            const aiClusters = splitGraphemes(aiFull, 'km');
            const LANE_PITCH = 194;
            const TICKET_PITCH = 110;

            const reducedMq = window.matchMedia('(prefers-reduced-motion: reduce)');
            const desktopMq = window.matchMedia('(min-width: 900px)');
            let still = reducedMq.matches;
            let desktop = desktopMq.matches;

            let nodeYs = [0, 0, 0, 0];
            let visible = false;
            let raf = 0;
            let lastTs = 0;

            const targetV = [0, 0, 0, 0];
            const targetP = [0, 0, 0, 0];
            const curV = [0, 0, 0, 0];
            const curP = [0, 0, 0, 0];
            let targetMidY = 0;
            let curMidY = 0;

            let lastLabelKey = '';
            let lastTyped = -1;
            let lastAvatarState = '';
            const setText = (el, v) => { if (el && el.textContent !== v) el.textContent = v; };

            // Layout reads ONLY inside measure() (init / ResizeObserver / resize) and readTargets() (scroll).
            const measure = () => {
                desktop = desktopMq.matches;
                for (const box of scaleBoxes) {
                    const nativeW = parseFloat(box.dataset.nativeW || '300');
                    const s = box.clientWidth / Math.max(1, nativeW);
                    box.style.setProperty('--scale', s.toFixed(4));
                }
                const wrapRect = stepsWrap.getBoundingClientRect();
                nodeYs = stepEls.map((el) => {
                    const r = el.getBoundingClientRect();
                    return (r.top - wrapRect.top) + r.height * 0.5;
                });
                const first = nodeYs[0] ?? 0;
                const last = nodeYs[nodeYs.length - 1] ?? first;
                track.style.top = `${first.toFixed(1)}px`;
                track.style.height = `${Math.max(1, last - first).toFixed(1)}px`;
                nodeEls.forEach((n, i) => {
                    n.style.top = `${nodeYs[i].toFixed(1)}px`;
                });
            };

            const readTargets = () => {
                if (still) {
                    for (let i = 0; i < 4; i++) {
                        targetV[i] = 0.5;
                        targetP[i] = 1;
                    }
                    targetMidY = nodeYs[3] ?? 0;
                    return;
                }
                const vh = window.innerHeight;
                const wrapRect = stepsWrap.getBoundingClientRect();
                targetMidY = vh * 0.5 - wrapRect.top;
                for (let i = 0; i < stepEls.length; i++) {
                    const r = stepEls[i].getBoundingClientRect();
                    const prog = blockProgress({ top: r.top, height: r.height }, vh);
                    targetV[i] = prog.v;
                    targetP[i] = prog.p;
                }
            };

            const snap = () => {
                for (let i = 0; i < 4; i++) {
                    curV[i] = targetV[i];
                    curP[i] = targetP[i];
                }
                curMidY = targetMidY;
            };

            // Pure write pass: transform, opacity, SVG stroke-dashoffset, and cached text changes.
            const render = () => {
                for (let i = 0; i < 4; i++) {
                    const d = blockDepth(curV[i], { reducedMotion: still });
                    deviceEls[i].style.transform = still
                        ? 'none'
                        : `translate3d(0, ${d.deviceY.toFixed(2)}px, 0) rotateX(${d.deviceRotateX.toFixed(3)}deg) scale(${d.deviceScale.toFixed(4)})`;
                    copyEls[i].style.transform = still ? 'none' : `translate3d(0, ${d.textY.toFixed(2)}px, 0)`;
                    copyEls[i].style.opacity = d.textOpacity.toFixed(3);
                }

                // Vertical "one order" thread + live order chip
                const th = threadState({ viewportMidY: curMidY, nodeYs, phoneP: curP[0], aiP: curP[3], reducedMotion: still });
                trackFill.style.transform = `scaleY(${th.fill.toFixed(4)})`;
                chip.style.transform = desktop
                    ? `translate3d(-50%, ${th.chipY.toFixed(1)}px, 0) translateY(-50%)`
                    : `translate3d(0, ${th.chipY.toFixed(1)}px, 0) translateY(-50%)`;
                nodeEls.forEach((n, i) => n.classList.toggle('is-passed', th.passed[i]));
                if (th.labelKey !== lastLabelKey) {
                    lastLabelKey = th.labelKey;
                    setText(chipText, chipLabels[th.labelKey] || '');
                }

                // Step 1 · Phone (QR order)
                const ph = phoneState(curP[0]);
                K.scanBeam.style.transform = `translate3d(0, ${(ph.scanLine * 136).toFixed(1)}px, 0)`;
                K.scanBeam.style.opacity = ph.scanActive.toFixed(3);
                K.scanCorners.style.opacity = ph.scanActive.toFixed(3);
                K.menuSheet.style.transform = `translate3d(0, ${((1 - ph.menuSlide) * 100).toFixed(2)}%, 0)`;
                for (let j = 0; j < 3; j++) {
                    const mv = ph.menuItems[j];
                    const itemEl = K['menuItem' + j];
                    if (itemEl) {
                        itemEl.style.opacity = mv.toFixed(3);
                        itemEl.style.transform = `translate3d(0, ${((1 - mv) * 14).toFixed(1)}px, 0)`;
                    }
                }
                K.addBtn0.style.transform = `scale(${(1 - 0.14 * ph.add1Pulse).toFixed(4)})`;
                K.tick0.style.opacity = ph.add1.toFixed(3);
                K.tick0.style.transform = `scale(${(0.6 + 0.4 * ph.add1).toFixed(4)})`;
                K.addBtn1.style.transform = `scale(${(1 - 0.14 * ph.add2Pulse).toFixed(4)})`;
                K.tick1.style.opacity = ph.add2.toFixed(3);
                K.tick1.style.transform = `scale(${(0.6 + 0.4 * ph.add2).toFixed(4)})`;
                K.cartBar.style.opacity = (ph.cartVisible * (1 - ph.sentBar)).toFixed(3);
                K.cartBar.style.transform = `translate3d(0, ${((1 - ph.cartVisible) * 18).toFixed(1)}px, 0)`;
                setText(K.cartSummary, ph.itemCount >= 2 ? K.cartSummary.dataset.two : K.cartSummary.dataset.one);
                const sendScale = 1 - 0.06 * Math.sin(Math.PI * ph.sendPress);
                K.sendBtn.style.transform = `scale(${sendScale.toFixed(4)})`;
                setText(K.sendBtn, ph.sending ? K.sendBtn.dataset.sending : K.sendBtn.dataset.send);
                K.sentBar.style.opacity = ph.sentBar.toFixed(3);
                K.sentBar.style.transform = `translate3d(0, ${((1 - ph.sentBar) * 14).toFixed(1)}px, 0)`;

                // Step 2 · Kitchen tablet
                const kt = kitchenState(curP[1]);
                K.bell.style.transform = `rotate(${kt.bellAngle.toFixed(2)}deg)`;
                const t49X = LANE_PITCH * kt.move;
                const t49Y = -10 * kt.lift + 16 * (1 - Math.min(1, kt.ticketLand));
                const t49S = (0.92 + 0.08 * kt.ticketLand) * (1 + 0.03 * kt.lift);
                const t49R = -1.6 * kt.lift;
                K.t49.style.opacity = kt.ticketOpacity.toFixed(3);
                K.t49.style.transform = `translate3d(${t49X.toFixed(1)}px, ${t49Y.toFixed(1)}px, 0) rotate(${t49R.toFixed(2)}deg) scale(${t49S.toFixed(4)})`;
                const shiftY = TICKET_PITCH * kt.shift;
                K.t48.style.transform = `translate3d(0, ${shiftY.toFixed(1)}px, 0)`;
                K.t47.style.transform = `translate3d(0, ${shiftY.toFixed(1)}px, 0)`;
                setText(K.cntNew, String(kt.newCount));
                setText(K.cntPrep, String(kt.prepCount));
                setText(K.tag49, kt.tag === 'preparing' ? K.tag49.dataset.prep : K.tag49.dataset.new);
                K.tag49.classList.toggle('is-prep', kt.tag === 'preparing');
                K.timerWrap.style.opacity = (kt.tag === 'preparing' ? 1 : 0).toFixed(3);
                K.timer.style.strokeDashoffset = (1 - kt.timer).toFixed(3);

                // Step 3 · Laptop dashboard
                const db = dashboardState(curP[2]);
                K.chartLine.style.strokeDashoffset = (1 - db.chartLine).toFixed(3);
                K.chartArea.style.opacity = db.chartArea.toFixed(3);
                K.chartDot.style.opacity = db.chartDot.toFixed(3);
                K.chartDot.style.transform = `translate3d(0, ${((1 - db.saleProgress) * 10).toFixed(1)}px, 0)`;
                setText(K.sales, formatMoney(db.salesAmount));
                K.salesBadge.style.opacity = db.badgeOpacity.toFixed(3);
                K.salesBadge.style.transform = `translate3d(0, ${((1 - db.badgeOpacity) * 5).toFixed(1)}px, 0) scale(${db.badgeScale.toFixed(4)})`;
                setText(K.orders, String(db.ordersCount));
                setText(K.profit, formatMoney(db.profitAmount));
                K.stockRing.style.strokeDashoffset = (1 - db.stockRingFill).toFixed(3);
                setText(K.stockLeft, String(db.stockLeft));

                // Step 4 · Phone (AI assistant, dark screen)
                const ai = aiState(curP[3], aiClusters.length);
                const nextAvatarState = ai.avatarThinking && !still ? 'thinking' : 'idle';
                if (nextAvatarState !== lastAvatarState) {
                    lastAvatarState = nextAvatarState;
                    K.aiAvatar?.setAttribute('data-state', nextAvatarState);
                }
                K.aiQuestionBubble.style.opacity = ai.questionOpacity.toFixed(3);
                K.aiQuestionBubble.style.transform = `translate3d(0, ${((1 - ai.questionOpacity) * 10).toFixed(1)}px, 0)`;
                if (ai.typedCount !== lastTyped) {
                    lastTyped = ai.typedCount;
                    setText(K.aiQuestionText, aiClusters.slice(0, ai.typedCount).join(''));
                }
                K.aiCursor.style.opacity = ai.typing && !still ? '1' : '0';
                K.aiThinking.style.opacity = ai.thinkingOpacity.toFixed(3);
                K.aiThinking.style.transform = `translate3d(0, ${((1 - ai.thinkingOpacity) * 6).toFixed(1)}px, 0)`;
                for (let d = 0; d < 3; d++) {
                    const wave = 0.5 + 0.5 * Math.sin(ai.thinkingPhase * Math.PI * 4 - d * 0.9);
                    const dot = K['aiDot' + d];
                    dot.style.opacity = (0.35 + 0.65 * wave).toFixed(3);
                    dot.style.transform = `translate3d(0, ${(-3 * wave).toFixed(1)}px, 0)`;
                }
                K.aiCard.style.opacity = ai.cardProgress.toFixed(3);
                K.aiCard.style.transform = `translate3d(0, ${((1 - ai.cardProgress) * 14).toFixed(1)}px, 0)`;
                for (let r = 0; r < 4; r++) {
                    const rv = ai.rows[r];
                    const rowEl = K['aiRow' + r];
                    rowEl.style.opacity = rv.toFixed(3);
                    rowEl.style.transform = `translate3d(${((1 - rv) * 12).toFixed(1)}px, 0, 0)`;
                }
                setText(K.aiNet, formatMoney(ai.netAmount));
                K.aiFootnote.style.opacity = ai.footnoteOpacity.toFixed(3);
            };

            const frame = (ts) => {
                raf = 0;
                if (!visible) return;
                const dt = lastTs ? (ts - lastTs) / 1000 : 1 / 60;
                lastTs = ts;

                let moving = false;
                for (let i = 0; i < 4; i++) {
                    curV[i] = smoothValue(curV[i], targetV[i], dt);
                    curP[i] = smoothValue(curP[i], targetP[i], dt);
                    if (!isSettled(curV[i], targetV[i]) || !isSettled(curP[i], targetP[i])) moving = true;
                }
                curMidY = smoothValue(curMidY, targetMidY, dt, 0.2);
                if (!isSettled(curMidY, targetMidY, 0.2)) moving = true;

                render();
                if (moving) {
                    raf = requestAnimationFrame(frame);
                } else {
                    lastTs = 0;
                }
            };

            const kick = () => {
                if (still || !visible || raf) return;
                lastTs = 0;
                raf = requestAnimationFrame(frame);
            };

            const onScroll = () => {
                if (still || !visible) return;
                readTargets();
                kick();
            };

            const onResize = () => {
                measure();
                readTargets();
                if (still) {
                    snap();
                    render();
                } else {
                    kick();
                }
            };

            const onReducedChange = (e) => {
                still = e.matches;
                if (raf) { cancelAnimationFrame(raf); raf = 0; }
                measure();
                readTargets();
                snap();
                render();
            };

            const ro = new ResizeObserver(onResize);
            ro.observe(stepsWrap);
            scaleBoxes.forEach((b) => ro.observe(b));

            const io = new IntersectionObserver(([entry]) => {
                visible = entry.isIntersecting;
                if (visible) {
                    measure();
                    readTargets();
                    if (still) { snap(); render(); } else { kick(); }
                } else if (raf) {
                    cancelAnimationFrame(raf);
                    raf = 0;
                    lastTs = 0;
                }
            }, { rootMargin: '160px 0px 160px 0px' });
            io.observe(root);

            window.addEventListener('scroll', onScroll, { passive: true });
            window.addEventListener('resize', onResize, { passive: true });
            reducedMq.addEventListener('change', onReducedChange);
            document.fonts?.ready.then(onResize);

            // Initial synchronous paint at current scroll position (or finished state for reduced motion).
            measure();
            readTargets();
            snap();
            render();

            this._cleanup = () => {
                if (raf) cancelAnimationFrame(raf);
                ro.disconnect();
                io.disconnect();
                window.removeEventListener('scroll', onScroll);
                window.removeEventListener('resize', onResize);
                reducedMq.removeEventListener('change', onReducedChange);
            };
        },
        destroy() {
            this._cleanup?.();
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
