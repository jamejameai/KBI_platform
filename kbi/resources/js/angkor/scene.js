/*
 * The homepage hero's 3D Angkor Wat. Mounted by the Alpine component `kbiAngkor` (resources/js/app.js),
 * loaded on demand so only the homepage downloads three.js.
 *
 * Opening (≈5.6 s, once): the temple is laid stone by stone while the camera pushes in and dawn turns to
 * sunrise. Then it rests; visitors can drag to look around, and on release it glides back.
 * Timing, framing and orbit maths live in motion.js (unit-tested); this file only wires them up.
 */
import * as THREE from 'three';
import { createMaterials } from './materials.js';
import { buildTemple } from './temple.js';
import { buildLandscape } from './landscape.js';
import { createEnvironment } from './environment.js';
import { T_END, CENTER_Z, buildFront, heroPose, framing, orbitFov, createOrbit, stepOrbit, quality, touchIntent } from './motion.js';

const ORBIT_TARGET = new THREE.Vector3(0, 16, CENTER_Z);
const ORBIT_RADIUS = 300;
const clamp = THREE.MathUtils.clamp;
const lerp = THREE.MathUtils.lerp;
const easeInOutCubic = (k) => (k < 0.5 ? 4 * k * k * k : 1 - Math.pow(-2 * k + 2, 3) / 2);

/**
 * @param {HTMLElement} stage  fills the hero; the canvas is appended to it
 * @param {{ ctas: HTMLElement, hint: HTMLElement, playBuild: boolean, onContextLost?: () => void }} options
 * @returns {{ dispose(): void }}
 */
export function mountAngkor(stage, { ctas, hint, playBuild, onContextLost = () => {} }) {
    const hero = stage.closest('.hero');
    const copy = ctas.closest('.hero-copy');
    const q = quality({ coarse: matchMedia('(pointer: coarse)').matches, width: innerWidth });
    const dpr = Math.min(window.devicePixelRatio || 1, q.dpr);
    const size = { w: Math.max(1, stage.clientWidth), h: Math.max(1, stage.clientHeight) };

    const renderer = new THREE.WebGLRenderer({ antialias: true });
    renderer.setPixelRatio(dpr);
    renderer.setSize(size.w, size.h);
    renderer.outputColorSpace = THREE.SRGBColorSpace;
    renderer.toneMapping = THREE.ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.08;
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = THREE.PCFShadowMap;   // three r187 retired PCFSoftShadowMap and falls back to this
    renderer.shadowMap.autoUpdate = false;
    renderer.shadowMap.needsUpdate = true;        // temple is static: bake shadows once instead of every frame
    const canvas = renderer.domElement;
    stage.appendChild(canvas);

    const scene = new THREE.Scene();
    const camera = new THREE.PerspectiveCamera(33, size.w / size.h, 1, 12000);
    const env = createEnvironment(scene, { shadow: q.shadow });
    const mats = createMaterials();
    const { waters } = buildTemple(scene, mats, { reflect: q.reflect, width: size.w, height: size.h, dpr });
    buildLandscape(scene, mats, { trees: q.trees });

    let t = T_END;                                // open directly on the finished golden-sunrise temple
    let textBottom = 0.58;
    let frozen = false;
    let hintQueued = false;
    let hintTimer = 0;
    let raf = 0;
    let last = 0;
    const orbit = createOrbit();
    const drag = { x: 0, y: 0, x0: 0, y0: 0, touch: false, pending: false };
    const pointer = { x: 0, y: 0, sx: 0, sy: 0 };
    const heroPos = new THREE.Vector3();
    const orbitPos = new THREE.Vector3();
    const look = new THREE.Vector3();

    /* Where the buttons end, as a fraction of the stage height. Uses layout offsets, which the scroll
       transform on .hero-copy does not change. */
    function measure() {
        textBottom = (copy.offsetTop + ctas.offsetTop + ctas.offsetHeight) / Math.max(1, stage.clientHeight);
    }

    function resize() {
        size.w = Math.max(1, stage.clientWidth);
        size.h = Math.max(1, stage.clientHeight);
        renderer.setSize(size.w, size.h);
        for (const w of waters) w.getRenderTarget().setSize(Math.round(size.w * dpr * q.reflect), Math.round(size.h * dpr * q.reflect));
        measure();
    }

    function applyCamera(dt) {
        const W = size.w, H = size.h;
        const p = heroPose(t);
        heroPos.set(p.x, p.y, p.z);
        pointer.sx += (pointer.x - pointer.sx) * 0.05;
        pointer.sy += (pointer.y - pointer.sy) * 0.05;
        const idle = clamp((t - (T_END - 0.6)) / 1.5, 0, 1) * (1 - orbit.g);   // gentle mouse parallax once settled
        heroPos.z += idle * pointer.sx * 14;
        heroPos.y = Math.max(1.9, heroPos.y - idle * pointer.sy * 1.2);

        const frame = framing({ width: W, height: H, textBottom, camY: heroPos.y, dist: Math.hypot(heroPos.x, heroPos.z - CENTER_Z) });
        look.set(0, heroPos.y, CENTER_Z);

        // Drag to look around: orbit the temple from a little higher up, centred lens, headline fades out.
        stepOrbit(orbit, dt, performance.now());
        const g = easeInOutCubic(orbit.g);
        camera.position.copy(heroPos);
        if (g > 0) {
            const a = Math.atan2(heroPos.z - CENTER_Z, heroPos.x) + orbit.yaw;
            const elev = clamp(0.17 + orbit.pitch, 0.05, 0.75);
            orbitPos.set(
                Math.cos(elev) * Math.cos(a) * ORBIT_RADIUS,
                ORBIT_TARGET.y + Math.sin(elev) * ORBIT_RADIUS,
                CENTER_Z + Math.cos(elev) * Math.sin(a) * ORBIT_RADIUS,
            );
            camera.position.lerp(orbitPos, g);
            look.lerp(ORBIT_TARGET, g);
        }
        const fullH = 2 * lerp(frame.horizonFrac, 0.5, g) * H;
        camera.fov = lerp(frame.fov, orbitFov(W / H), g);
        camera.aspect = W / fullH;
        camera.setViewOffset(W, fullH, 0, 0, W, H);
        camera.updateProjectionMatrix();
        camera.lookAt(look);
        copy.style.opacity = g > 0 ? String(1 - g) : '';
    }

    let frameCount = 0;
    function frame(now) {
        raf = 0;
        frameCount++;
        const dt = last ? Math.min(0.05, (now - last) / 1000) : 0;
        last = now;
        if (!frozen) t = Math.min(T_END, t + dt);
        mats.uFront.value = buildFront(t);
        env.applyEnv(t);
        applyCamera(dt);
        env.sky.position.copy(camera.position);
        const ready = t >= T_END;
        canvas.classList.toggle('can-drag', ready);
        if (ready && !hintQueued) {
            hintQueued = true;
            hintTimer = setTimeout(() => hint.classList.add('is-shown'), 600);
        }
        renderer.render(scene, camera);
        canvas.classList.add('is-in');
        if (moving()) raf = requestAnimationFrame(frame);
    }

    /* Power: draw only while something changes — the opening, a drag or its glide back, or the mouse
       parallax settling — and never while the hero is off-screen. Input, resizing and scrolling back wake it. */
    let visible = true;
    const moving = () => visible && (t < T_END || orbit.dragging || orbit.g > 0
        || Math.abs(pointer.x - pointer.sx) + Math.abs(pointer.y - pointer.sy) > 0.0005);
    function wake() {
        if (raf || !visible) return;
        last = 0;
        raf = requestAnimationFrame(frame);
    }

    /* ---------- input ---------- */
    const onWindowPointer = (e) => {
        pointer.x = e.clientX / innerWidth - 0.5;
        pointer.y = e.clientY / innerHeight - 0.5;
        wake();
    };
    const onDown = (e) => {
        if (t < T_END || e.button > 0) return;
        drag.x = drag.x0 = e.clientX;
        drag.y = drag.y0 = e.clientY;
        drag.touch = e.pointerType === 'touch';
        try { canvas.setPointerCapture(e.pointerId); } catch { /* synthetic events have no capture target */ }
        // A finger may be starting to scroll the page: decide on its first clear movement.
        if (drag.touch) drag.pending = true;
        else beginDrag();
    };
    const beginDrag = () => {
        orbit.dragging = true;
        hero.classList.add('is-dragging');
        hint.classList.add('is-gone');
        wake();
    };
    const onMove = (e) => {
        if (drag.pending) {
            const intent = touchIntent(e.clientX - drag.x0, e.clientY - drag.y0);
            if (intent === 'pending') return;
            drag.pending = false;
            if (intent === 'scroll') return;
            drag.x = e.clientX;
            drag.y = e.clientY;
            beginDrag();
            return;
        }
        if (!orbit.dragging) return;
        const dx = e.clientX - drag.x, dy = e.clientY - drag.y;
        drag.x = e.clientX;
        drag.y = e.clientY;
        orbit.yaw -= dx * 0.0065;
        if (!drag.touch) orbit.pitch = clamp(orbit.pitch + dy * 0.003, -0.12, 0.55);
    };
    const onUp = () => {
        drag.pending = false;
        if (!orbit.dragging) return;
        orbit.dragging = false;
        orbit.releasedAt = performance.now();
        orbit.yaw = Math.atan2(Math.sin(orbit.yaw), Math.cos(orbit.yaw));   // glide back the short way round
        hero.classList.remove('is-dragging');
    };
    const onContextLostEvent = (e) => {
        e.preventDefault();
        onContextLost();
    };
    window.addEventListener('pointermove', onWindowPointer, { passive: true });
    canvas.addEventListener('pointerdown', onDown);
    canvas.addEventListener('pointermove', onMove);
    canvas.addEventListener('pointerup', onUp);
    canvas.addEventListener('pointercancel', onUp);
    canvas.addEventListener('webglcontextlost', onContextLostEvent);
    const resizeObserver = new ResizeObserver(() => { resize(); wake(); });
    resizeObserver.observe(stage);
    const visibilityObserver = new IntersectionObserver(([entry]) => {
        visible = entry.isIntersecting;
        wake();
    });
    visibilityObserver.observe(stage);
    const onPageVisible = () => { if (!document.hidden) wake(); };
    document.addEventListener('visibilitychange', onPageVisible);
    document.fonts?.ready.then(() => { measure(); wake(); });

    measure();
    raf = requestAnimationFrame(frame);

    if (import.meta.env.DEV) {
        // Dev-only hooks for visual checks and poster rendering; stripped from production builds.
        window.__kbiAngkor = {
            setTime: (v) => { t = v; wake(); },
            freeze: (on) => { frozen = on; wake(); },
            frames: () => frameCount,
            orbit,
            stats: () => meshStats(scene),
        };
    }

    return {
        dispose() {
            cancelAnimationFrame(raf);
            clearTimeout(hintTimer);
            hint.classList.remove('is-shown');
            window.removeEventListener('pointermove', onWindowPointer);
            document.removeEventListener('visibilitychange', onPageVisible);
            canvas.removeEventListener('webglcontextlost', onContextLostEvent);
            resizeObserver.disconnect();
            visibilityObserver.disconnect();
            scene.traverse((o) => {
                o.geometry?.dispose();
                for (const m of [].concat(o.material ?? [])) m.dispose();
            });
            for (const w of waters) w.dispose();
            mats.stoneDepth?.dispose();
            renderer.dispose();
            canvas.remove();
            hero.classList.remove('is-dragging');
            copy.style.opacity = '';
            if (import.meta.env.DEV) delete window.__kbiAngkor;
        },
    };
}

/** Dev check: counts and a positional checksum of the stone and plant meshes (compared with the reference). */
function meshStats(scene) {
    let meshes = 0, vertices = 0, sum = 0;
    scene.traverse((o) => {
        const pos = o.isMesh && o.geometry.getAttribute('color') ? o.geometry.getAttribute('position') : null;
        if (!pos) return;
        meshes++;
        vertices += pos.count;
        for (let i = 0; i < pos.count; i++) sum += pos.getX(i) + o.position.x + pos.getY(i) + o.position.y + pos.getZ(i) + o.position.z;
    });
    return { meshes, vertices, sum: Math.round(sum * 100) / 100 };
}
