/*
 * Home hero: a cut-open shophouse that builds itself floor by floor. Visitors drag to turn it, step into a room with
 * one click, drag to look around inside, and click "See it work" to break the 3D shophouse apart step by step and
 * reveal the clean KBI project review video.
 * Everything is pre-rendered pictures (resources/js/hero-shop), so there is no WebGL and nothing runs once the
 * motion has finished. Camera moves and layer disassembly are CSS transitions (resources/css/hero.css).
 */
import { SHORT_VIEW, STACKED_BELOW, cameraFor, dockTags, focusCenterFor, keepInView, step, viewTarget } from './camera.js';
import { clamp, loadPlan, nearest, projector, turnSteps } from './turn.js';
import { REVIEW_TIMING, pickVideoTier } from './review.js';

const START_AT_LATEST_MS = 1400;   // slow network: start the opening even if a floor is still downloading
const OPENING_MS = 2550;           // brisk, crisp architectural build — fast, never rushed
const CAMERA_MS = 820;             // .hero-cam transition
const DEGREES_PER_WIDTH = 55;      // dragging across the whole house
const SWING = 7;                   // the small swing after the opening that shows the shop can turn
const TAP_SLOP = { mouse: 5, touch: 9, pen: 9 };

const reduceMotion = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
const easeOut = (p) => 1 - (1 - p) ** 3;
const easeInOut = (p) => (p < 0.5 ? 4 * p ** 3 : 1 - (-2 * p + 2) ** 3 / 2);
const svgPath = (points) => `M${points.map(([x, y]) => `${(x * 20).toFixed(1)} ${(y * 16.8).toFixed(1)}`).join('L')}Z`;

document.addEventListener('alpine:init', () => {
    window.Alpine.data('kbiHero', () => {
        // Not reactive on purpose: these change on every frame of a drag.
        let scene, order, steps, plan, turnSize;
        let turn = 0, shown = 0, frame = 0, touched = false, movingUntil = 0;
        let view = { x: 0, y: 0, scale: 1 };
        let stopDrag = null, scrollLocked = false, videoLoaded = false, breakRaf = 0;
        const pictures = new Map(), requested = new Map(), timers = [], reviewTimers = [], watchers = [];

        const clearReviewTimers = () => {
            cancelAnimationFrame(breakRaf);
            breakRaf = 0;
            while (reviewTimers.length) clearTimeout(reviewTimers.pop());
        };
        const lockScroll = () => {
            if (scrollLocked) return;
            scrollLocked = true;
            const gap = innerWidth - document.documentElement.clientWidth;
            document.documentElement.style.overflow = 'hidden';
            if (gap > 0) document.body.style.paddingRight = `${gap}px`;
        };
        const unlockScroll = () => {
            if (!scrollLocked) return;
            scrollLocked = false;
            document.documentElement.style.overflow = '';
            document.body.style.paddingRight = '';
        };

        return {
            room: null,
            near: null,          // the room under the mouse
            review: 'idle',      // 'idle' | 'breaking' | 'open' | 'closing' | 'reassembling'
            videoPlaying: false,
            videoEnded: false,

            init() {
                scene = JSON.parse(this.$refs.scene.textContent);
                order = Object.keys(scene.rooms);
                const small = innerWidth < STACKED_BELOW;
                turnSize = small ? 800 : 1280;
                steps = turnSteps(scene.turn, small ? 2 : 1);
                plan = loadPlan(steps, SWING);

                const layers = [...this.$refs.cam.querySelectorAll('.hero-layer img')];
                const ready = Promise.all(layers.map((img) => img.decode().catch(() => {})));
                const late = new Promise((ok) => timers.push(setTimeout(ok, START_AT_LATEST_MS)));
                Promise.race([ready, late]).then(() => {
                    this.$root.classList.add('is-on');
                    timers.push(setTimeout(() => { this.finishOpening(); this.invite(); }, OPENING_MS));
                });

                const resize = new ResizeObserver(() => this.room && this.aim(false));
                resize.observe(this.$root);
                const seen = new IntersectionObserver(([e]) => { if (!e.isIntersecting && this.room && this.review === 'idle') this.close(false); });
                seen.observe(this.$root);
                watchers.push(resize, seen);
            },
            destroy() {
                timers.forEach(clearTimeout);
                clearReviewTimers();
                watchers.forEach((w) => w.disconnect());
                cancelAnimationFrame(frame);
                stopDrag?.();
                unlockScroll();
            },
            finishOpening() {
                this.$root.classList.add('is-on', 'is-done');
            },

            /* ---------- turning the shop ---------- */

            /** After the opening: one small swing, so people see that the shop can be turned. */
            async invite() {
                const net = navigator.connection;
                if (touched || this.review !== 'idle' || reduceMotion() || net?.saveData || /2g|3g/.test(net?.effectiveType ?? '')) return;
                await this.loadTurns(plan.first);
                const box = this.$refs.house.getBoundingClientRect();
                if (touched || this.room || this.review !== 'idle' || document.hidden || box.bottom < 120 || box.top > innerHeight - 120) return;
                this.animateTurn((p) => -SWING * Math.sin(Math.PI * p) ** 2, 1750);
            },
            loadTurns(list) {
                return Promise.all(list.map((t) => {
                    if (!requested.has(t)) {
                        const img = new Image();
                        img.src = `${this.$root.dataset.turns}${t - scene.turn.min}-${turnSize}.webp`;
                        requested.set(t, img.decode().then(() => pictures.set(t, img)).catch(() => {}));
                    }
                    return requested.get(t);
                }));
            },
            /** The visitor reaches for the shop: fetch every angle, a few first. */
            reach() {
                touched = true;
                return this.loadTurns(plan.first).then(() => { this.loadTurns(plan.rest); });
            },
            setTurn(t) {
                turn = clamp(t, scene.turn.min, scene.turn.max);
                this.$root.style.setProperty('--turned', ((turn - scene.turn.min) / (scene.turn.max - scene.turn.min)).toFixed(4));
                const next = nearest(pictures.keys(), turn);
                if (next === shown) return;
                shown = next;
                if (next !== 0) {
                    const canvas = this.$refs.turn, img = pictures.get(next);
                    if (canvas.width !== img.naturalWidth) Object.assign(canvas, { width: img.naturalWidth, height: img.naturalHeight });
                    const c = canvas.getContext('2d');
                    c.clearRect(0, 0, canvas.width, canvas.height);
                    c.drawImage(img, 0, 0);
                }
                this.$root.classList.toggle('is-turned', next !== 0);
                this.placeLabels(next);
            },
            /** Labels and clickable areas follow the picture on screen. */
            placeLabels(t) {
                const p = projector(scene, t), cam = this.$refs.cam;
                cam.style.setProperty('--col', `${p(scene.rooms.sales.at.label)[0]}%`);
                for (const [key, { at }] of Object.entries(scene.rooms)) {
                    const label = cam.querySelector(`[data-label="${key}"]`).style;
                    const [x, y] = p(at.label), [cx, cy] = p(at.chip);
                    Object.entries({ '--x': x, '--y': y, '--cx': cx, '--cy': cy }).forEach(([name, v]) => label.setProperty(name, `${v}%`));
                    cam.querySelector(`[data-room="${key}"]`).setAttribute('d', svgPath(at.area.map(p)));
                    cam.querySelector(`[data-outline="${key}"]`)?.setAttribute('d', svgPath(at.outline.map(p)));
                }
            },
            /** Run `at(progress)` -> degrees for `ms`. */
            animateTurn(at, ms) {
                cancelAnimationFrame(frame);
                if (reduceMotion()) return this.setTurn(at(1));
                const start = performance.now();
                const tick = (now) => {
                    const p = clamp((now - start) / ms, 0, 1);
                    this.setTurn(at(p));
                    if (p < 1) frame = requestAnimationFrame(tick);
                };
                frame = requestAnimationFrame(tick);
            },
            turnTo(to, ms, ease = easeOut) {
                const from = turn, goal = clamp(to, scene.turn.min, scene.turn.max);
                this.animateTurn((p) => from + (goal - from) * ease(p), ms);
            },
            /** The two small arrow buttons: the same move without dragging. */
            async turnBy(by) {
                if (this.review !== 'idle') return;
                this.finishOpening();
                await this.reach();
                if (!this.room && this.review === 'idle') this.turnTo(turn + by, 560, easeInOut);
            },

            /* ---------- dragging: turns the shop, or looks around inside a room ---------- */

            press(e) {
                if (this.review !== 'idle') return;
                if (!e.isPrimary || e.button !== 0 || e.target.closest('a, button')) return;
                const inside = !!this.room;
                if (!inside && !e.target.closest('.hero-house')) return;
                if (inside && performance.now() < movingUntil) return;   // the camera is still on its way
                stopDrag?.();
                if (!inside) { this.reach(); this.finishOpening(); cancelAnimationFrame(frame); }

                const start = { x: e.clientX, y: e.clientY, turn }, id = e.pointerId, slop = TAP_SLOP[e.pointerType] ?? 9;
                let from = null, dragging = false, last = { x: e.clientX, y: e.clientY, t: e.timeStamp }, speed = { x: 0, y: 0 };
                const move = (ev) => {
                    if (ev.pointerId !== id) return;
                    const dx = ev.clientX - start.x, dy = ev.clientY - start.y;
                    if (!dragging) {
                        if (Math.hypot(dx, dy) < slop) return;
                        dragging = true;
                        this.near = null;
                        this.$root.classList.add('is-dragging');
                        if (inside) {
                            const now = new DOMMatrix(getComputedStyle(this.$refs.cam).transform);   // may still be gliding
                            from = { x: now.e, y: now.f };
                            order.forEach((key) => this.load(key));
                        }
                    }
                    const dt = Math.max(1, ev.timeStamp - last.t);
                    speed = { x: speed.x * 0.4 + ((ev.clientX - last.x) / dt) * 0.6, y: speed.y * 0.4 + ((ev.clientY - last.y) / dt) * 0.6 };
                    last = { x: ev.clientX, y: ev.clientY, t: e.timeStamp };
                    if (inside) this.moveCamera({ ...view, x: from.x + dx, y: from.y + dy }, 'is-instant');
                    else this.setTurn(start.turn + (dx / this.$refs.house.offsetWidth) * DEGREES_PER_WIDTH);
                };
                const end = (ev) => {
                    if (ev.pointerId !== id) return;
                    stopDrag();
                    if (!dragging) return;
                    if (ev.type === 'pointerup') {   // the click that ends a drag is not a click
                        const swallow = (c) => { c.stopPropagation(); c.preventDefault(); };
                        addEventListener('click', swallow, { capture: true, once: true });
                        setTimeout(() => removeEventListener('click', swallow, true), 60);
                    }
                    if (ev.timeStamp - last.t > 80 || reduceMotion()) return;   // it was held still before letting go
                    if (inside) this.moveCamera({ ...view, x: view.x + speed.x * 170, y: view.y + speed.y * 170 }, 'is-gliding');
                    else this.turnTo(turn + ((speed.x * 190) / this.$refs.house.offsetWidth) * DEGREES_PER_WIDTH, 560);
                };
                addEventListener('pointermove', move);
                addEventListener('pointerup', end);
                addEventListener('pointercancel', end);
                stopDrag = () => {
                    removeEventListener('pointermove', move);
                    removeEventListener('pointerup', end);
                    removeEventListener('pointercancel', end);
                    this.$root.classList.remove('is-dragging');
                    stopDrag = null;
                };
            },

            /* ---------- rooms ---------- */

            /** Fetch a room's sharp close-up; it fades in over the house once decoded. */
            load(key) {
                const img = this.$refs.cam.querySelector(`[data-close="${key}"]`);
                if (!img || img.src) return;
                img.src = innerWidth < STACKED_BELOW ? img.dataset.small : img.dataset.large;
                img.decode().then(() => img.classList.add('is-ready')).catch(() => {});
            },
            point(key, event) {
                if (this.review !== 'idle') return;
                this.load(key);
                if (event.pointerType === 'mouse' && !stopDrag) this.near = key;
            },
            open(key) {
                if (this.review !== 'idle') return;
                const fromHouse = !this.room;
                touched = true;
                this.finishOpening();
                this.load(key);
                this.near = null;
                this.room = key;
                this.travel();
                if (turn !== 0) this.turnTo(0, 560, easeInOut);   // close-ups exist for the resting view: swing back while flying in
                else cancelAnimationFrame(frame);
                this.aim(true);
                if (!fromHouse) return;
                // The text swaps in at the top of the hero: bring it into view if the visitor had scrolled on.
                if (this.$root.getBoundingClientRect().top < -80) this.$root.scrollIntoView({ block: 'start' });
                this.$nextTick(() => this.$refs.detail.focus({ preventScroll: true }));
            },
            go(by) {
                this.open(step(order, this.room, by));
            },
            /** A click anywhere that is not another room, a link or a button steps back out. */
            stepOut(event) {
                if (this.review !== 'idle' || !this.room || event.target.closest('a, button, [data-room]')) return;
                this.close();
            },
            close(refocus = true) {
                if (!this.room) return;
                const label = this.$refs.cam.querySelector(`[data-label="${this.room}"]`);
                this.room = null;
                this.near = null;
                this.travel();
                view = { x: 0, y: 0, scale: 1 };
                const cam = this.$refs.cam;
                cam.classList.remove('is-instant', 'is-gliding', 'is-focusing');
                cam.style.transform = '';
                cam.style.setProperty('--z', 1);
                if (refocus) timers.push(setTimeout(() => !this.room && label?.focus({ preventScroll: true }), CAMERA_MS));   // once it is visible again
            },
            /** Labels step aside while the camera travels. */
            travel() {
                const ms = reduceMotion() ? 0 : CAMERA_MS;
                stopDrag?.();
                movingUntil = performance.now() + ms;
                this.$root.classList.add('is-moving');
                timers.push(setTimeout(() => { if (performance.now() >= movingUntil - 20) this.$root.classList.remove('is-moving'); }, ms));
            },
            /** Where the hero is and what the camera should look at, in px. */
            stage() {
                const house = this.$refs.house;
                const box = { x: house.offsetLeft, y: house.offsetTop, w: house.offsetWidth };
                const target = viewTarget({ width: this.$root.clientWidth, height: this.$root.clientHeight, viewHeight: innerHeight, houseTop: box.y, houseHeight: house.offsetHeight });
                return { house: box, frame: scene.frame, target };
            },
            aim(animate) {
                const c = cameraFor({ ...this.stage(), room: scene.rooms[this.room] });
                this.moveCamera(c, animate ? '' : 'is-instant');
                this.$refs.cam.style.setProperty('--z', c.scale);
            },
            moveCamera(to, how) {
                view = keepInView(to, this.stage());
                const cam = this.$refs.cam;
                cam.classList.toggle('is-instant', how === 'is-instant');
                cam.classList.toggle('is-gliding', how === 'is-gliding');
                cam.classList.remove('is-focusing');
                cam.style.transform = `translate(${view.x}px, ${view.y}px) scale(${view.scale})`;
                this.placeTags();
            },
            /** Inside a room, the other places are always one click away: at their spot, or docked at the edge of the view. */
            placeTags() {
                const { house, frame } = this.stage(), w = house.w * view.scale, h = (w * frame.h) / frame.w;
                const left = house.x + view.x, top = house.y + view.y, wide = innerWidth >= STACKED_BELOW || innerHeight <= SHORT_VIEW;
                const bottom = Math.min(this.$root.clientHeight, innerHeight) - 20;
                const area = wide ? { left: innerWidth * 0.5, right: innerWidth - 20, top: Math.min(124, innerHeight * 0.2), bottom } : { left: 12, right: innerWidth - 12, top: this.$root.clientHeight * 0.55, bottom };
                const spot = (key) => ({ x: left + (scene.rooms[key].tag[0] / 100) * w, y: top + (scene.rooms[key].tag[1] / 100) * h });
                const others = order.filter((key) => key !== this.room);
                const label = (key) => this.$refs.cam.querySelector(`[data-label="${key}"]`);
                const note = spot(this.room);
                const tags = others.map((key) => ({ ...spot(key), w: label(key).querySelector('.hero-label-name').offsetWidth + 24, h: 36 }));
                dockTags(tags, area, [{ x: note.x, y: note.y - 34, w: 200, h: 46 }]).forEach(({ x, y }, i) => {
                    label(others[i]).style.setProperty('--ix', `${((x - left) / w) * 100}%`);
                    label(others[i]).style.setProperty('--iy', `${((y - top) / h) * 100}%`);
                });
            },

            /* ---------- "See it work": 3D shophouse step-by-step break -> clean video review ---------- */

            /** Escape closes the video review first, or steps out of an open room. */
            handleEscape() {
                if (this.review !== 'idle') return this.closeReview();
                this.close();
            },
            /** Space / K pauses or resumes the review video while it is open. */
            handleReviewKey(event) {
                if (this.review !== 'open') return;
                if (event.key !== ' ' && event.key.toLowerCase() !== 'k') return;
                if (event.target instanceof Element && event.target.closest('button, input, a')) return;
                event.preventDefault();
                this.toggleVideo();
            },
            prepareVideo() {
                const video = this.$refs.reviewVideo;
                if (!video || videoLoaded) return;
                videoLoaded = true;
                const tier = pickVideoTier(innerWidth);
                const sources = [
                    { src: video.dataset.webm, type: 'video/webm' },
                    { src: tier === '720' ? video.dataset.mp4Small : video.dataset.mp4Large, type: 'video/mp4' },
                    { src: video.dataset.mp4Large, type: 'video/mp4' },
                ];
                const seenSrc = new Set();
                for (const { src, type } of sources) {
                    if (!src || seenSrc.has(src)) continue;
                    seenSrc.add(src);
                    const el = document.createElement('source');
                    el.src = src;
                    el.type = type;
                    video.appendChild(el);
                }
                video.load();
            },
            openReview() {
                if (this.review === 'breaking' || this.review === 'open') return;
                clearReviewTimers();
                stopDrag?.();
                touched = true;
                this.finishOpening();
                cancelAnimationFrame(frame);

                if (this.room) {
                    this.room = null;
                    this.near = null;
                    view = { x: 0, y: 0, scale: 1 };
                }

                this.prepareVideo();

                if (this.$root.getBoundingClientRect().top < -24) {
                    this.$root.scrollIntoView({ block: 'start', behavior: reduceMotion() ? 'auto' : 'smooth' });
                }

                if (reduceMotion()) {
                    if (turn !== 0) this.setTurn(0);
                    this.review = 'open';
                    lockScroll();
                    this.playVideo(true);
                    this.$nextTick(() => this.$refs.reviewClose?.focus({ preventScroll: true }));
                    return;
                }

                const startBreak = () => {
                    const { house, frame: fr } = this.stage();
                    const focus = focusCenterFor({
                        width: this.$root.clientWidth,
                        height: this.$root.clientHeight,
                        viewHeight: innerHeight,
                        house,
                        frame: fr,
                    });
                    const cam = this.$refs.cam;
                    cam.classList.remove('is-instant', 'is-gliding');
                    cam.classList.add('is-focusing');
                    void cam.offsetWidth;

                    breakRaf = requestAnimationFrame(() => {
                        breakRaf = 0;
                        cam.style.transform = `translate(${focus.x}px, ${focus.y}px) scale(${focus.scale})`;
                        cam.style.setProperty('--z', focus.scale);
                        this.review = 'breaking';

                        reviewTimers.push(setTimeout(() => {
                            this.review = 'open';
                            lockScroll();
                            this.playVideo(true);
                            this.$nextTick(() => this.$refs.reviewClose?.focus({ preventScroll: true }));
                        }, REVIEW_TIMING.REVEAL_AT_MS));
                    });
                };

                if (turn !== 0) {
                    this.turnTo(0, REVIEW_TIMING.TURN_RESET_MS, easeInOut);
                    reviewTimers.push(setTimeout(startBreak, REVIEW_TIMING.TURN_RESET_MS));
                } else {
                    startBreak();
                }
            },
            closeReview(refocus = true) {
                if (this.review === 'idle' || this.review === 'closing' || this.review === 'reassembling') return;
                const wasOpen = this.review === 'open';
                clearReviewTimers();

                const video = this.$refs.reviewVideo;
                if (video) video.pause();
                this.videoPlaying = false;
                unlockScroll();

                const cam = this.$refs.cam;
                if (reduceMotion()) {
                    cam.classList.remove('is-focusing', 'is-instant', 'is-gliding');
                    cam.style.transform = '';
                    cam.style.setProperty('--z', 1);
                    this.review = 'idle';
                    if (refocus) this.$nextTick(() => this.$refs.seeBtn?.focus({ preventScroll: true }));
                    return;
                }

                this.review = 'closing';
                const waitVideo = wasOpen ? REVIEW_TIMING.CLOSE_VIDEO_MS : 0;

                reviewTimers.push(setTimeout(() => {
                    this.review = 'reassembling';
                    cam.classList.remove('is-instant', 'is-gliding');
                    cam.classList.add('is-focusing');
                    cam.style.transform = '';
                    cam.style.setProperty('--z', 1);

                    reviewTimers.push(setTimeout(() => {
                        cam.classList.remove('is-focusing');
                        this.review = 'idle';
                        if (refocus) this.$refs.seeBtn?.focus({ preventScroll: true });
                    }, REVIEW_TIMING.REASSEMBLE_MS));
                }, waitVideo));
            },
            playVideo(restart = false) {
                const video = this.$refs.reviewVideo;
                if (!video) return;
                if (restart) {
                    video.currentTime = 0;
                    this.videoEnded = false;
                }
                const promise = video.play();
                if (promise && typeof promise.catch === 'function') promise.catch(() => {});
            },
            toggleVideo() {
                const video = this.$refs.reviewVideo;
                if (!video) return;
                if (this.videoEnded || video.ended) {
                    this.playVideo(true);
                } else if (video.paused) {
                    this.playVideo(false);
                } else {
                    video.pause();
                }
            },
        };
    });
});
