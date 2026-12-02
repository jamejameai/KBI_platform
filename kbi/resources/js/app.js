/*
 * KBI client runtime. Alpine is provided by Livewire 3 — do not import it.
 * Motion: CSS transitions + Alpine x-transition; no animation library (the home hero's 3D scene loads on demand).
 */
import { chooseMode, shouldPlayBuild, posterDelay, posterLayout, POSTER_TIP_FRAC } from './angkor/motion.js';
import {
    STEP_DURATIONS, HOLD_SECONDS, advancePlayback, viewportFraction, scrollParallax, stepBadge,
    phoneState, kitchenState, dashboardState, aiState,
    smoothValue, isSettled, splitGraphemes, formatMoney,
} from './story/motion.js';
import './jj/jj.js';   // registers Alpine "kbiJJ" (home "Ask JJ" section and /demo)
import './solutions/solutions.js';   // registers Alpine "kbiSolutions" (home "All solutions" panel)
import './pricing/plan-path.js';   // registers Alpine "kbiPlanPath" (home pricing growth path)
import './demo/try-it.js';   // registers Alpine "kbiTryIt", "kbiLedger", "kbiMenu", "kbiDashboard" (home "Try it")
import './auth/modal.js';   // registers Alpine "kbiAuthModal" (log-in / sign-up pop-up on site pages)
import './auth/media.js';   // registers Alpine "kbiAuthMedia" (video panel of the log-in / sign-up card)
import './portal/sidebar.js';   // registers Alpine "kbiPortalSidebar" (collapsible & scalable owner sidebar)
import './portal/chart.js';     // registers Alpine "kbiPortalChart" (rounded line analytics chart)
import './dashboard/charts.js';   // registers Alpine "kbiLineChart", "kbiBarChart", "kbiDonutChart" (portal dashboard)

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
                    playBuild: shouldPlayBuild(),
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
     * Home "See it work" live product showcase: normal website scroll with calm auto-play on view.
     * Each step arrives fresh at 0%, glides into focus with subtle scroll parallax, auto-plays calmly
     * to completion (~4.6–5.2s), freezes on the final result for ~1.8s, then auto-replays smoothly
     * while visible. Stops immediately offscreen (0% idle GPU) and resets fresh when scrolled away.
     */
    Alpine.data('kbiSeeItWork', () => ({
        init() {
            const root = this.$el;
            const stepEls = [...root.querySelectorAll('[data-step]')];
            const copyEls = [...root.querySelectorAll('[data-copy]')];
            const deviceEls = [...root.querySelectorAll('[data-device]')];
            const pillEls = [...root.querySelectorAll('[data-pill]')];
            const pill0Text = root.querySelector('[data-pill-text="0"]');
            const barEls = [...root.querySelectorAll('[data-bar]')];
            const scaleBoxes = [...root.querySelectorAll('[data-native-w]')];

            const K = {};
            root.querySelectorAll('[data-k]').forEach((el) => { K[el.dataset.k] = el; });

            const aiFull = K.aiQuestionText?.dataset.full || '';
            const aiClusters = splitGraphemes(aiFull, 'km');
            const LANE_PITCH = 194;
            const TICKET_PITCH = 110;

            const reducedMq = window.matchMedia('(prefers-reduced-motion: reduce)');
            let still = reducedMq.matches;
            let sectionVisible = false;
            let raf = 0;
            let lastTs = 0;

            const states = stepEls.map(() => ({
                phase: still ? 'holding' : 'idle',
                p: still ? 1 : 0,
                hold: 0,
                inView: false,
            }));
            const targetV = [0.5, 0.5, 0.5, 0.5];
            const curV = [0.5, 0.5, 0.5, 0.5];

            let lastTyped = -1;
            let lastAvatarState = '';
            const setText = (el, v) => { if (el && el.textContent !== v) el.textContent = v; };

            const measureScales = () => {
                for (const box of scaleBoxes) {
                    const nativeW = parseFloat(box.dataset.nativeW || '300');
                    const s = box.clientWidth / Math.max(1, nativeW);
                    box.style.setProperty('--scale', s.toFixed(4));
                }
            };

            const readScrollTargets = () => {
                if (still) {
                    for (let i = 0; i < 4; i++) targetV[i] = 0.5;
                    return;
                }
                const vh = window.innerHeight;
                for (let i = 0; i < stepEls.length; i++) {
                    const r = stepEls[i].getBoundingClientRect();
                    targetV[i] = viewportFraction({ top: r.top, height: r.height }, vh);
                }
            };

            const renderStepMeta = (i) => {
                const st = states[i];
                const px = scrollParallax(curV[i], { reducedMotion: still });
                deviceEls[i].style.transform = still ? 'none' : `translate3d(0, ${px.deviceY.toFixed(2)}px, 0)`;
                copyEls[i].style.transform = still ? 'none' : `translate3d(0, ${px.textY.toFixed(2)}px, 0)`;
                if (barEls[i]) barEls[i].style.transform = `scaleX(${st.p.toFixed(4)})`;
                const badge = stepBadge(i, st.p);
                const pill = pillEls[i];
                if (pill) {
                    pill.classList.toggle('is-done', still || badge.done);
                    pill.classList.toggle('is-playing', !still && st.phase === 'playing' && !badge.done);
                    if (i === 0 && pill0Text) {
                        setText(pill0Text, badge.key === 'sent' ? pill.dataset.sent : pill.dataset.ordering);
                    }
                }
            };

            const renderScreens = () => {
                for (let i = 0; i < 4; i++) renderStepMeta(i);

                // Step 1 · Phone (QR order)
                const ph = phoneState(states[0].p);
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
                K.cartBar.style.opacity = (ph.cartVisible * ph.cartFadeOut).toFixed(3);
                K.cartBar.style.transform = `translate3d(0, ${((1 - ph.cartVisible) * 18).toFixed(1)}px, 0)`;
                setText(K.cartSummary, ph.itemCount >= 2 ? K.cartSummary.dataset.two : K.cartSummary.dataset.one);
                const sendScale = 1 - 0.06 * Math.sin(Math.PI * ph.sendPress);
                K.sendBtn.style.transform = `scale(${sendScale.toFixed(4)})`;
                setText(K.sendBtn, ph.sending ? K.sendBtn.dataset.sending : K.sendBtn.dataset.send);
                K.sentBar.style.opacity = ph.sentBar.toFixed(3);
                K.sentBar.style.transform = `translate3d(0, ${((1 - ph.sentBar) * 14).toFixed(1)}px, 0)`;

                // Step 2 · Kitchen tablet
                const kt = kitchenState(states[1].p);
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
                const db = dashboardState(states[2].p);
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
                const ai = aiState(states[3].p, aiClusters.length);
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
                if (still || !sectionVisible) return;
                const dt = lastTs ? (ts - lastTs) / 1000 : 1 / 60;
                lastTs = ts;

                let active = false;
                for (let i = 0; i < 4; i++) {
                    const st = states[i];
                    if ((st.phase === 'playing' || st.phase === 'holding') && st.inView) {
                        const next = advancePlayback(st, dt, STEP_DURATIONS[i], HOLD_SECONDS);
                        st.phase = next.phase;
                        st.p = next.p;
                        st.hold = next.hold;
                        active = true;
                    }
                    curV[i] = smoothValue(curV[i], targetV[i], dt);
                    if (!isSettled(curV[i], targetV[i])) active = true;
                }

                renderScreens();
                if (active) {
                    raf = requestAnimationFrame(frame);
                } else {
                    lastTs = 0;
                }
            };

            const kick = () => {
                if (still || !sectionVisible || raf) return;
                lastTs = 0;
                raf = requestAnimationFrame(frame);
            };

            const onScroll = () => {
                if (still || !sectionVisible) return;
                readScrollTargets();
                kick();
            };

            const onResize = () => {
                measureScales();
                readScrollTargets();
                if (still) {
                    for (let i = 0; i < 4; i++) curV[i] = 0.5;
                    renderScreens();
                } else {
                    kick();
                }
            };

            const onReducedChange = (e) => {
                still = e.matches;
                if (raf) { cancelAnimationFrame(raf); raf = 0; }
                for (let i = 0; i < 4; i++) {
                    if (still) {
                        states[i].phase = 'holding';
                        states[i].p = 1;
                        states[i].hold = 0;
                        stepEls[i].classList.add('is-in');
                        curV[i] = 0.5;
                        targetV[i] = 0.5;
                    } else if (states[i].inView) {
                        states[i].phase = 'playing';
                        states[i].p = 0;
                        states[i].hold = 0;
                    } else {
                        states[i].phase = 'idle';
                        states[i].p = 0;
                        states[i].hold = 0;
                    }
                }
                measureScales();
                renderScreens();
                if (!still) kick();
            };

            const ro = new ResizeObserver(onResize);
            scaleBoxes.forEach((b) => ro.observe(b));

            const sectionIo = new IntersectionObserver(([entry]) => {
                sectionVisible = entry.isIntersecting;
                if (sectionVisible) {
                    measureScales();
                    readScrollTargets();
                    if (still) renderScreens(); else kick();
                } else if (raf) {
                    cancelAnimationFrame(raf);
                    raf = 0;
                    lastTs = 0;
                }
            }, { rootMargin: '200px 0px 200px 0px' });
            sectionIo.observe(root);

            const stepIo = new IntersectionObserver((entries) => {
                if (still) return;
                const vh = window.innerHeight;
                let resetAny = false;
                for (const entry of entries) {
                    const i = Number(entry.target.dataset.step);
                    const st = states[i];
                    if (!st) continue;
                    if (entry.intersectionRatio >= 0.08) {
                        entry.target.classList.add('is-in');
                    }
                    const readyToPlay = entry.isIntersecting
                        && (entry.intersectionRatio >= 0.35 || entry.intersectionRect.height >= vh * 0.42);
                    if (readyToPlay) {
                        st.inView = true;
                        if (st.phase === 'idle') {
                            st.phase = 'playing';
                            st.p = 0;
                            st.hold = 0;
                        }
                        kick();
                    } else if (!entry.isIntersecting) {
                        st.inView = false;
                        if (st.phase !== 'idle') {
                            st.phase = 'idle';
                            st.p = 0;
                            st.hold = 0;
                            resetAny = true;
                        }
                    }
                }
                if (resetAny) renderScreens();
            }, { threshold: [0, 0.08, 0.35, 0.55] });
            stepEls.forEach((el) => stepIo.observe(el));

            window.addEventListener('scroll', onScroll, { passive: true });
            window.addEventListener('resize', onResize, { passive: true });
            reducedMq.addEventListener('change', onReducedChange);
            document.fonts?.ready.then(onResize);

            // Initial synchronous paint: finished if reduced motion, fresh 0% otherwise.
            if (still) stepEls.forEach((el) => el.classList.add('is-in'));
            measureScales();
            readScrollTargets();
            for (let i = 0; i < 4; i++) curV[i] = targetV[i];
            renderScreens();

            this._cleanup = () => {
                if (raf) cancelAnimationFrame(raf);
                ro.disconnect();
                sectionIo.disconnect();
                stepIo.disconnect();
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
