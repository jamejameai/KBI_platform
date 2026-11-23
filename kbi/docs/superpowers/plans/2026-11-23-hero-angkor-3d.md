# Homepage Hero — 3D Angkor Wat Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the flat SVG Angkor Wat on `/` with the approved three.js scene — stone-by-stone build in ~5.5 s, centred headline, drag to look around — with a still-image fallback, in Khmer and English.

**Architecture:** Server-rendered hero (Blade) keeps all text as real HTML. An Alpine component `kbiAngkor` decides 3D vs poster, then lazily imports `resources/js/angkor/scene.js`, which assembles focused modules (geometry, materials, temple, landscape, environment) and runs a render-on-demand loop. All timing/framing/orbit maths lives in a pure module `motion.js`, unit-tested with Node's built-in test runner.

**Tech Stack:** Laravel 13 + Blade + Livewire 3 (Alpine), Tailwind 4, Vite 8, three.js 0.187.0, `node --test`, PHPUnit.

**Spec:** `kbi/docs/superpowers/specs/2026-11-22-hero-angkor-3d-design.md`
**Reference implementation (approved by the owner):** `kbi/docs/superpowers/specs/2026-11-22-hero-angkor-3d-preview.html` — single-file prototype on three r170 from a CDN. Port its geometry, numbers, colours, shaders and behaviour; section names below refer to its `/* ---------- … ---------- */` headers and function names.

## Global Constraints

- Work only inside `kbi/`. The Flutter app at the repo root has someone else's uncommitted changes — never stage or edit them. Stage files by explicit path.
- Follow `kbi/CLAUDE.md`: Laravel Boost is installed before any application change (Task 1).
- three.js `0.187.0`, exact version; loaded only by the homepage through a dynamic `import()`.
- Opening length `T_END = 5.6` s. Build front `13.5 → 71` m over `0.15–4.85` s, `0.5 − 0.5·cos(πk)` ease. Sunrise `0 → 1` over `0.8–5.4` s, cubic in-out ease.
- Camera end position `(-254, 2.4, -66)`, temple centre `z = 4`, looking level at `(0, camY, 4)`. Start offset: angle `+0.12` rad, distance `+42` m, height `+5` m, all scaled by `e = (1 − t/T_END)³`.
- Composition: `topFrac = min(0.74, textBottom + 0.045)`; `horizonFrac = topFrac + (1 − topFrac)·0.62`; the central tower tip (65 m) lands on `topFrac`.
- Drag to look around after the build: blend in over 0.45 s, hold 1.6 s after release, glide back (`1 − e^(−3.2·dt)`), blend out over 0.6 s once `|yaw| < 0.25` and `|pitch| < 0.08`. Orbit radius 300 m round `(0, 16, 4)`, elevation `clamp(0.17 + pitch, 0.05, 0.75)`; `yaw −= dx·0.0065`; mouse only: `pitch = clamp(pitch + dy·0.003, −0.12, 0.55)`.
- Quality — desktop: pixel ratio ≤ 2, shadow map 4096, reflection 0.6× screen, 760 tree attempts. Coarse pointer or width < 768: ≤ 1.5, 2048, 0.5×, 380.
- Poster (still image) instead of 3D when: no WebGL, Save-Data on, not ready by 2500 ms after navigation start, the module fails to load, or the WebGL context is lost.
- The build plays once per browser session (`sessionStorage['kbi:angkor-built']`); later views and reduced motion start finished.
- Colours, light and sky values: exactly as in the reference (`C` palette, `dawn`/`rise`, sky shader, ACES exposure 1.08).
- Copy: existing strings only, plus `Drag to look around` → `អូសដើម្បីមើលជុំវិញ`.

## Review Focus

1. **Short or narrow screens and Khmer** (1280×600, 390×664 in Khmer): the tower tip stays under the buttons and the buttons stay clickable; when text is very tall `topFrac` clamps at 0.74 → Task 2 test `framing clamps topFrac at 0.74`, Task 6 screenshots.
2. **Announcement bar shown:** the hero must not slide under it → Task 3 test `test_home_hero_stays_below_the_announcement_bar`.
3. **Phones:** a vertical swipe over the temple scrolls the page, a sideways swipe turns it, taps on the buttons work → Task 5, Step 6.
4. **Leaving and coming back:** hero scrolled off-screen, tab switched, window resized after the build → still draws and re-frames → Task 5, Step 7.
5. **Lost WebGL context** (phones backgrounding the browser): the poster appears, never a blank hero → Task 5, Step 8.

---

### Task 1: Preconditions — Laravel Boost, branch, three.js, JS test runner

**Files:**
- Modify: `kbi/composer.json`, `kbi/composer.lock`, `kbi/package.json`, `kbi/package-lock.json`
- Created by Boost: whatever `boost:install` writes (it regenerates `kbi/AGENTS.md` / `kbi/CLAUDE.md`)

**Interfaces:**
- Produces: npm script `test:js` = `node --test "resources/js/angkor/*.test.js"`; dependency `three@0.187.0`.

- [ ] **Step 1: Branch**

Run (repo root): `git switch -c feat/hero-angkor-3d`
Expected: `Switched to a new branch 'feat/hero-angkor-3d'` (the Flutter edits stay uncommitted in the working tree).

- [ ] **Step 2: Install Laravel Boost** (required by `kbi/CLAUDE.md`)

Run: `cd kbi && composer require laravel/boost --dev && php artisan boost:install`
Expected: install succeeds; when asked for agents/editors choose Claude Code. Re-read `kbi/AGENTS.md` and follow its guidelines in the remaining tasks.

- [ ] **Step 3: Add three.js and the test script**

Run: `npm install --save-dev --save-exact three@0.187.0`, then add `"test:js": "node --test \"resources/js/angkor/*.test.js\""` to `scripts`.
Expected: `package.json` shows `"three": "0.187.0"`.

- [ ] **Step 4: Baseline**

Run: `php artisan test`
Expected: all tests pass (≈96).

- [ ] **Step 5: Commit**

```bash
git add kbi/composer.json kbi/composer.lock kbi/package.json kbi/package-lock.json kbi/AGENTS.md kbi/CLAUDE.md kbi/docs/superpowers
git status --short kbi   # add any other file Boost created, by path
git commit -m "chore(kbi): add Laravel Boost and three.js for the 3D hero"
```

---

### Task 2: Pure motion maths (`motion.js`)

**Files:**
- Create: `kbi/resources/js/angkor/motion.js`
- Test: `kbi/resources/js/angkor/motion.test.js`

**Interfaces:**
- Produces (all pure, no imports):
  - `T_END = 5.6`, `LOAD_BUDGET_MS = 2500`, `FINAL = { x: -254, y: 2.4, z: -66 }`, `CENTER_Z = 4`, `TOWER_TIP = 65`
  - `buildFront(t: number): number` — metres
  - `sunrise(t: number): number` — 0..1
  - `heroPose(t: number): { x, y, z }`
  - `framing({ width, height, textBottom, camY, dist }): { fov, fullHeight, topFrac, horizonFrac }` — `fov` in degrees for the full (shifted) frame of height `fullHeight`
  - `orbitFov(aspect: number): number` — `clamp(deg(2·atan(tan(29°)/aspect)), 30, 75)`
  - `createOrbit(): { yaw: 0, pitch: 0, g: 0, dragging: false, releasedAt: -1e9 }`
  - `stepOrbit(orbit, dtSeconds: number, nowMs: number): void` — mutates
  - `quality({ coarse: boolean, width: number }): { dpr, shadow, reflect, trees }`
  - `chooseMode({ webgl: boolean, saveData: boolean, elapsedMs: number }): '3d' | 'poster'`
  - `shouldPlayBuild({ reducedMotion: boolean, seenThisSession: boolean }): boolean`

- [ ] **Step 1: Write the failing tests**

```js
import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as m from './motion.js';

const near = (a, b, eps = 1e-6) => assert.ok(Math.abs(a - b) < eps, `${a} ≈ ${b}`);

test('build front rises 13.5 → 71 m with a sine ease', () => {
    near(m.buildFront(0), 13.5); near(m.buildFront(0.15), 13.5);
    near(m.buildFront(0.15 + 4.7 / 2), 42.25); near(m.buildFront(4.85), 71); near(m.buildFront(99), 71);
});
test('sunrise runs 0 → 1 between 0.8 s and 5.4 s', () => {
    near(m.sunrise(0.8), 0); near(m.sunrise(3.1), 0.5); near(m.sunrise(5.4), 1);
});
test('camera ends exactly on the hero shot and starts further back and higher', () => {
    const end = m.heroPose(m.T_END); near(end.x, -254); near(end.y, 2.4); near(end.z, -66);
    const start = m.heroPose(0), d = (p) => Math.hypot(p.x, p.z - m.CENTER_Z);
    near(d(start) - d(end), 42, 1e-6); near(start.y, 7.4);
});
test('framing puts the tower tip exactly on topFrac', () => {
    const W = 1440, H = 860, camY = 2.4, dist = Math.hypot(-254, -70);
    const f = m.framing({ width: W, height: H, textBottom: 0.5, camY, dist });
    near(f.topFrac, 0.545); near(f.horizonFrac, 0.545 + 0.455 * 0.62);
    near(f.fullHeight, 2 * f.horizonFrac * H);
    const focal = (f.fullHeight / 2) / Math.tan((f.fov * Math.PI / 180) / 2);
    near((f.horizonFrac * H - focal * (m.TOWER_TIP - camY) / dist) / H, f.topFrac, 1e-9);
});
test('framing clamps topFrac at 0.74 when the text is very tall', () => {
    near(m.framing({ width: 390, height: 664, textBottom: 0.9, camY: 2.4, dist: 263 }).topFrac, 0.74);
});
test('orbit blends in while dragging, holds 1.6 s after release, then glides home', () => {
    const o = m.createOrbit(); o.dragging = true;
    m.stepOrbit(o, 0.45, 0); near(o.g, 1);
    o.dragging = false; o.releasedAt = 1000; o.yaw = 1.2;
    m.stepOrbit(o, 0.5, 2000); near(o.yaw, 1.2);                       // still holding
    for (let i = 0; i < 400; i++) m.stepOrbit(o, 1 / 60, 3000 + i * 16);
    near(o.yaw, 0, 1e-3); near(o.g, 0);
});
test('quality steps down on phones', () => {
    assert.deepEqual(m.quality({ coarse: false, width: 1440 }), { dpr: 2, shadow: 4096, reflect: 0.6, trees: 760 });
    assert.deepEqual(m.quality({ coarse: true, width: 1440 }), { dpr: 1.5, shadow: 2048, reflect: 0.5, trees: 380 });
    assert.deepEqual(m.quality({ coarse: false, width: 700 }), { dpr: 1.5, shadow: 2048, reflect: 0.5, trees: 380 });
});
test('poster when there is no WebGL, Save-Data is on, or loading took too long', () => {
    assert.equal(m.chooseMode({ webgl: true, saveData: false, elapsedMs: 800 }), '3d');
    assert.equal(m.chooseMode({ webgl: false, saveData: false, elapsedMs: 0 }), 'poster');
    assert.equal(m.chooseMode({ webgl: true, saveData: true, elapsedMs: 0 }), 'poster');
    assert.equal(m.chooseMode({ webgl: true, saveData: false, elapsedMs: 2501 }), 'poster');
});
test('the build plays once per session and never with reduced motion', () => {
    assert.equal(m.shouldPlayBuild({ reducedMotion: false, seenThisSession: false }), true);
    assert.equal(m.shouldPlayBuild({ reducedMotion: false, seenThisSession: true }), false);
    assert.equal(m.shouldPlayBuild({ reducedMotion: true, seenThisSession: false }), false);
});
```

- [ ] **Step 2: Run to verify it fails**

Run: `cd kbi && npm run test:js`
Expected: FAIL — `Cannot find module …/motion.js`.

- [ ] **Step 3: Implement `motion.js`**

Formulas are fixed by Global Constraints; `framing` and `stepOrbit` port the reference's `applyCamera` framing block and `updateOrbit` (with `performance.now()` replaced by the `nowMs` argument). `focal = (horizonFrac − topFrac)·height / ((TOWER_TIP − camY)/dist)`; `fov = deg(2·atan(horizonFrac·height / focal))`.

- [ ] **Step 4: Run to verify it passes**

Run: `npm run test:js` — Expected: 9 tests pass.

- [ ] **Step 5: Commit**

```bash
git add kbi/resources/js/angkor/motion.js kbi/resources/js/angkor/motion.test.js
git commit -m "feat(kbi): hero motion maths — build front, framing, orbit, fallback rules"
```

---

### Task 3: Hero markup, copy, styles and poster fallback markup

**Files:**
- Create: `kbi/resources/views/components/hero-words.blade.php`
- Modify: `kbi/resources/views/site/home.blade.php` (hero section, currently lines 9–34)
- Delete: `kbi/resources/views/site/partials/angkor.blade.php`
- Modify: `kbi/resources/css/app.css` — replace the hero block (`.hero` … `.hero-angkor` media queries, ~L229–270), delete all `.ak-*` rules (~L271–280) and `@keyframes ak-*` (~L488–497), update the reduced-motion block (~L522–523)
- Modify: `kbi/lang/km.json` — add `"Drag to look around": "អូសដើម្បីមើលជុំវិញ"`
- Test: `kbi/tests/Feature/PagesTest.php`

**Interfaces:**
- Produces (DOM contract used by Tasks 4–5): `<section class="hero …" x-data="kbiAngkor" x-parallax>` containing `x-ref="stage"` (canvas host), `x-ref="poster"` (`<template>` holding the poster `<picture>`), `x-ref="copy"`, `x-ref="ctas"`, `x-ref="hint"`. Poster files: `public/images/hero/angkor-wide.webp` (1920×1080), `public/images/hero/angkor-tall.webp` (1080×1920), produced in Task 6.

- [ ] **Step 1: Write the failing tests**

```php
public function test_home_hero_has_3d_stage_poster_fallback_and_hint(): void
{
    $this->get(route('home'))->assertOk()
        ->assertSee('x-data="kbiAngkor"', false)->assertSee('x-ref="stage"', false)->assertSee('x-ref="ctas"', false)
        ->assertSee('images/hero/angkor-wide.webp', false)->assertSee('images/hero/angkor-tall.webp', false)
        ->assertSee('<noscript>', false)->assertSee('hero--under-nav', false)
        ->assertSee('class="hero-word"', false)->assertSee('Drag to look around')
        ->assertSee('Run your whole business in one place.')
        ->assertDontSee('ak-rise', false);
    $this->withSession(['locale' => 'km'])->get(route('home'))->assertSee('អូសដើម្បីមើលជុំវិញ');
}

public function test_home_hero_stays_below_the_announcement_bar(): void
{
    \App\Models\Announcement::create(['title_en' => 'Maintenance tonight', 'audience' => 'public', 'is_published' => true]);
    $this->get(route('home'))->assertSee('Maintenance tonight')->assertDontSee('hero--under-nav', false);
}
```

- [ ] **Step 2: Run to verify they fail**

Run: `php artisan test --filter=home_hero` — Expected: both FAIL (`x-data="kbiAngkor"` / `hero--under-nav` not found).

- [ ] **Step 3: `<x-hero-words :text :start=120 :step=70 />`**

Renders `<span class="hero-words" aria-hidden="true">` with one `<span class="hero-word" style="--d: {start + (i+1)·step}">word</span>` per whitespace-separated word, single spaces between them.

- [ ] **Step 4: Hero markup in `home.blade.php`**

```blade
@php($heroTitle = $t('hero', 'title', __('Run your whole business in one place.')))
@php($after = 120 + count(preg_split('/\s+/u', trim($heroTitle))) * 70)
@php($poster = '<picture class="hero-poster"><source media="(max-aspect-ratio: 3/4)" srcset="'.asset('images/hero/angkor-tall.webp').'" type="image/webp"><img src="'.asset('images/hero/angkor-wide.webp').'" alt="" width="1920" height="1080" decoding="async"></picture>')
<section class="hero {{ $announcement ? '' : 'hero--under-nav' }}" x-data="kbiAngkor" x-parallax aria-labelledby="hero-title">
    <div class="hero-stage" x-ref="stage" aria-hidden="true">
        <template x-ref="poster">{!! $poster !!}</template>
        <noscript>{!! $poster !!}</noscript>
    </div>
    <div class="hero-copy" x-ref="copy">
        <a href="{{ route('demo') }}" class="hero-announce hero-rise" style="--d: 0"><x-ai-avatar :size="26" />
            <span class="hero-announce-new">{{ __('New') }}</span><span class="hero-announce-dot" aria-hidden="true"></span>
            <span class="hero-announce-text">{{ __('Your AI assistant speaks Khmer and English') }}</span><span class="hero-announce-arrow" aria-hidden="true">→</span></a>
        <h1 id="hero-title" class="hero-title"><span class="sr-only">{{ $heroTitle }}</span><x-hero-words :text="$heroTitle" /></h1>
        <p class="hero-lead"><span class="hero-rise" style="--d: {{ $after + 140 }}">{{ __('Sales, stock, orders and profit — in Khmer and English.') }}</span></p>
        <div class="hero-ctas" x-ref="ctas">
            <a href="{{ route('register') }}" class="btn btn-primary btn-lg hero-rise group" style="--d: {{ $after + 240 }}">{{ __('Start free') }} <span aria-hidden="true">→</span></a>
            <a href="#film" class="btn btn-glass btn-lg hero-rise" style="--d: {{ $after + 300 }}">{{ __('See it work') }} <span aria-hidden="true">↓</span></a>
        </div>
    </div>
    <p class="hero-hint" x-ref="hint" aria-hidden="true">{{ icon_svg('move-horizontal', 'h-4 w-4') }}<span>{{ __('Drag to look around') }}</span></p>
</section>
```

- [ ] **Step 5: Styles in `app.css`** (values from the reference's `<style>` block)

```css
.hero { position: relative; overflow: hidden; height: 100svh; min-height: 560px; background: linear-gradient(#c9d0d8, #e2d8cc 70%, #e6e0d5); }
.hero--under-nav { margin-top: -4rem; }
.hero--under-nav .hero-copy { padding-top: calc(4rem + clamp(12px, 4.2vh, 44px)); }
.hero-stage { position: absolute; inset: 0; z-index: 0; transform: translateY(calc(var(--sp, 0) * 70px)); }
.hero-stage canvas { display: block; width: 100%; height: 100%; opacity: 0; transition: opacity 1s var(--ease-out); touch-action: pan-y; user-select: none; }
.hero-stage canvas.is-in { opacity: 1; } .hero-stage canvas.can-drag { cursor: grab; } .hero.is-dragging, .hero.is-dragging canvas { cursor: grabbing; }
.hero-poster img { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: 50% 100%; }
.hero-copy { position: relative; z-index: 2; padding-top: clamp(12px, 4.2vh, 44px); width: min(940px, calc(100vw - 32px)); margin: 0 auto; text-align: center; pointer-events: none;
  opacity: calc(1 - var(--sp, 0) * 0.9); transform: translateY(calc(var(--sp, 0) * -40px)); transition: opacity .3s; }
.hero-copy a { pointer-events: auto; }
```
Then port the reference's `.announce`, `.title` (+ Khmer variant), `.lead`, `.ctas`, `.cta.secondary`, `.hint` rules onto `.hero-announce*` (`.hero-announce-dot` = reference `.dot`), `.hero-title`, `.hero-lead`, `.hero-ctas`, `.btn-glass`, `.hero-hint` (+ `.is-shown`, `.is-gone`), keeping the site's `.btn` / `.btn-lg` sizing. The reference `.rv` animation becomes `.hero-rise, .hero-word` (`.hero-word` is `inline-block`, `@keyframes hero-rise`). Reduced motion: replace `.hero-copy, .hero-angkor { … }` and `.ak-birds { … }` with `.hero-copy, .hero-stage { opacity: 1; transform: none; } .hero-rise, .hero-word { opacity: 1; transform: none; filter: none; animation: none; }`.

- [ ] **Step 6: Delete the SVG partial and add the Khmer string**

- [ ] **Step 7: Run tests**

Run: `php artisan test` — Expected: all pass, including both new tests and the existing `Run your whole business in one place.` / Khmer headline assertions.

- [ ] **Step 8: Commit**

```bash
git add kbi/resources/views/components/hero-words.blade.php kbi/resources/views/site/home.blade.php kbi/resources/css/app.css kbi/lang/km.json kbi/tests/Feature/PagesTest.php
git rm kbi/resources/views/site/partials/angkor.blade.php
git commit -m "feat(kbi): centred hero headline with stage, poster fallback and drag hint"
```

---

### Task 4: The 3D scene (port of the reference)

**Files:**
- Create: `kbi/resources/js/angkor/geometry.js`, `materials.js`, `temple.js`, `landscape.js`, `environment.js`, `scene.js`
- Modify: `kbi/resources/js/app.js` — register `Alpine.data('kbiAngkor')` (minimal: mount only)

**Interfaces:**
- Consumes: Task 2 `motion.js`; Task 3 DOM refs.
- Produces:
  - `geometry.js`: `C` (palette), `prep`, `box`, `cone`, `cyl`, `pyramid`, `ico`, `gable`, `redentShape`, `redent` (reference "geometry helpers", unchanged); `makePiece(scene, geoms, { mat, depthMat = null, shadow = true }): THREE.Mesh` (reference `addPiece` without the obsolete `start/dur/kind` arguments and without `pieces` bookkeeping; base-centred pivot kept).
  - `materials.js`: `createMaterials(): { stone, stoneDepth, nature, uFront }` — reference "Build-up" block verbatim (`BLOCK_GLSL`, `onBeforeCompile` replacements, cap colour `vec3(0.95, 0.88, 0.74)`); `uFront` is the shared `{ value }` uniform.
  - `temple.js`: `buildTemple(scene, mats, { reflect, width, height, dpr }): { waters }` — reference `tower`, `gopura`, `pavilion`, `ring`, `stairs`, `library`, `pool` and the "build Angkor Wat" section, every number unchanged; timing arguments dropped.
  - `landscape.js`: `buildLandscape(scene, mats, { trees }): void` — reference "jungle + sugar palms" with `rng(11)`; loop count = `trees`.
  - `environment.js`: `createEnvironment(scene, { shadow }): { sky, key, applyEnv(t) }` — reference sky shader, fog, hemisphere/key/fill lights, ground; `applyEnv` uses `sunrise(t)` from `motion.js`.
  - `scene.js`: `mountAngkor(stage: HTMLElement, { ctas: HTMLElement, hint: HTMLElement, playBuild: boolean, onContextLost?: () => void }): { dispose(): void }`.

- [ ] **Step 1: Port the modules**

Renderer settings, camera blend (hero framing via `framing()` + `heroPose()` + idle parallax `z += idle·sx·14`, `y = max(1.9, y − idle·sy·1.2)`, `idle = clamp((t − (T_END − 0.6))/1.5)·(1 − g)`; orbit blend via `stepOrbit()`), pointer handlers, hint timing (show 600 ms after `t ≥ T_END`, hide on first drag) and canvas fade-in follow the reference's camera, UI and loop sections. `textBottom` is measured with layout offsets (`ctas.offsetTop + ctas.offsetHeight` plus the `.hero-copy` offset, divided by the stage height) so the scroll transform does not skew it; re-measure on `document.fonts.ready` and on stage resize. `t` starts at `playBuild ? 0 : T_END`. The drag cursor class goes on the hero (`is-dragging`). Dev-only hook: `if (import.meta.env.DEV) window.__kbiAngkor = { setTime(v), freeze(on) }`.

- [ ] **Step 2: Minimal `kbiAngkor`**

`init()` dynamically imports `./angkor/scene.js` and calls `mountAngkor(this.$refs.stage, { ctas: this.$refs.ctas, hint: this.$refs.hint, playBuild: true })`; `destroy()` calls `dispose()`.

- [ ] **Step 3: Build**

Run: `npm run build` — Expected: success; `ls public/build/assets` shows a separate `scene-*.js` chunk; `grep -l WebGLRenderer public/build/assets/*.js` lists only that chunk.

- [ ] **Step 4: Visual check against the reference** (dev servers in the background: `npm run dev`, `php artisan serve --port=8010`)

At 1440×860 open `http://127.0.0.1:8010/`, call `__kbiAngkor.freeze(true)` and `setTime(2.1)`, `setTime(3.35)`, `setTime(5.6)`; open the reference preview the same way (`__freeze = true; __preview.setTime(…)`).
Expected: same temple, colours, ragged stone front, joints, reflection and framing (tower tip just under the buttons); console free of errors.

- [ ] **Step 5: Drag check**

Dispatch pointerdown/move on the canvas (as in the reference session) after `setTime(5.6)`.
Expected: the headline fades, the temple turns; after release + 1.6 s it glides back and the headline returns.

- [ ] **Step 6: Commit**

```bash
git add kbi/resources/js/angkor kbi/resources/js/app.js
git commit -m "feat(kbi): three.js Angkor Wat scene in the hero"
```

---

### Task 5: Fallbacks, once-per-session, and power use

**Files:**
- Modify: `kbi/resources/js/app.js` (`kbiAngkor`), `kbi/resources/js/angkor/scene.js`

**Interfaces:**
- Consumes: `chooseMode`, `shouldPlayBuild`, `quality`, `LOAD_BUDGET_MS` from `motion.js` (static import in `app.js` — it is tiny and three-free).

- [ ] **Step 1: Decide the mode in `kbiAngkor.init()`**

WebGL probe: a throwaway canvas with `getContext('webgl2') || getContext('webgl')` inside try/catch. `saveData = !!navigator.connection?.saveData`. Before importing: `chooseMode({ webgl, saveData, elapsedMs: 0 })`; after `mountAngkor` returns: `chooseMode({ webgl: true, saveData: false, elapsedMs: performance.now() })` — `'poster'` ⇒ `dispose()` and show the poster. Any import/mount error ⇒ poster. `showPoster()` clones `$refs.poster.content` into the stage once.

- [ ] **Step 2: Once per session**

`seen` = `sessionStorage.getItem('kbi:angkor-built') === '1'` (try/catch → false); `playBuild = shouldPlayBuild({ reducedMotion: matchMedia('(prefers-reduced-motion: reduce)').matches, seenThisSession: seen })`; set the key to `'1'` once mounted.

- [ ] **Step 3: Quality**

`scene.js` reads `quality({ coarse: matchMedia('(pointer: coarse)').matches, width: innerWidth })` for pixel ratio, shadow map size, reflection scale and tree count.

- [ ] **Step 4: Render only when something changes**

The loop keeps scheduling frames while `t < T_END`, while dragging, while `orbit.g > 0`, or while the smoothed pointer still moves (`|x − sx| + |y − sy| > 0.0005`); otherwise it stops. `pointermove`, stage `ResizeObserver`, `document.fonts.ready` and the hero becoming visible wake it. An `IntersectionObserver` on the stage stops scheduling while the hero is off-screen.

- [ ] **Step 5: Context lost**

`webglcontextlost` on the canvas → `onContextLost()` → `kbiAngkor.showPoster()` after `dispose()`.

- [ ] **Step 6: Phones** (Review Focus 3) — emulate a 390×844 touch device

Expected: a vertical swipe on the temple scrolls the page; a sideways swipe turns it; tapping **Start free** navigates.

- [ ] **Step 7: Leave and come back** (Review Focus 4)

After the build: scroll to the pricing section and back; switch tabs and back; resize 1440→1024 wide.
Expected: the temple is drawn each time and re-framed under the buttons; `performance` shows no frames being drawn while idle off-screen.

- [ ] **Step 8: Lost context** (Review Focus 5)

Run `document.querySelector('.hero-stage canvas').getContext('webgl2').getExtension('WEBGL_lose_context').loseContext()`.
Expected: the poster appears in place of the 3D; no console errors.

- [ ] **Step 9: Run all tests and build**

Run: `npm run test:js && php artisan test && npm run build` — Expected: all pass.

- [ ] **Step 10: Commit**

```bash
git add kbi/resources/js/app.js kbi/resources/js/angkor/scene.js
git commit -m "feat(kbi): hero falls back to a still image, plays once per visit and sleeps when idle"
```

---

### Task 6: Poster images and final checks

**Files:**
- Create: `kbi/public/images/hero/angkor-wide.webp`, `kbi/public/images/hero/angkor-tall.webp`
- Modify: `kbi/tests/Feature/PagesTest.php`

- [ ] **Step 1: Failing test — the posters exist**

Add to `test_home_hero_has_3d_stage_poster_fallback_and_hint`:
`$this->assertFileExists(public_path('images/hero/angkor-wide.webp')); $this->assertFileExists(public_path('images/hero/angkor-tall.webp'));`
Run: `php artisan test --filter=home_hero` — Expected: FAIL (file missing).

- [ ] **Step 2: Render the posters** (dev servers running)

Hide `.hero-copy, .site-nav, .hero-hint` with `visibility: hidden` (keeps layout, so framing is unchanged), `__kbiAngkor.freeze(true); setTime(5.6)`. Wide: 1920×1080 viewport → screenshot to `kbi/storage/app/angkor-wide.png`. Tall: emulate 540×960 at device pixel ratio 2 → `kbi/storage/app/angkor-tall.png`. Convert:
`ffmpeg -y -i storage/app/angkor-wide.png -vf scale=1920:-2 -c:v libwebp -quality 80 public/images/hero/angkor-wide.webp` and the same with `scale=1080:-2` for the tall one; delete the PNGs.
Expected: each WebP under 250 KB; the finished temple with its reflection, no text.

- [ ] **Step 3: Run the test** — Expected: PASS.

- [ ] **Step 4: Screenshot matrix** (Review Focus 1) — compare with the reference

1440×860, 1440×744, 1280×600 (English); 390×844 and 390×664 (Khmer); reduced motion (finished temple at once, words without animation); a second homepage visit in the same tab (no build). Expected for each: tower tip under the buttons (or, at the 0.74 clamp, the temple fully below the buttons), text legible, buttons clickable, no console errors.

- [ ] **Step 5: Full verification**

Run: `npm run test:js && php artisan test && npm run build` — Expected: all pass.

- [ ] **Step 6: Commit**

```bash
git add kbi/public/images/hero kbi/tests/Feature/PagesTest.php
git commit -m "feat(kbi): still-image fallback posters for the 3D hero"
```
