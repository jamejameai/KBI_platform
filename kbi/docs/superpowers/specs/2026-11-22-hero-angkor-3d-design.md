# Homepage hero — 3D Angkor Wat + headline

Date: 2026-11-22 · Status: draft for approval · Scope: the first screen of `/` only

## Why

The hero currently shows a flat, sage-green SVG drawing of Angkor Wat (`resources/views/site/partials/angkor.blade.php`). It reads as a demo and is not accurate. Angkor Wat is a national symbol — it is on the flag — so for Cambodian visitors a careless version reflects badly on KBI. The owner wants an accurate, clean, modern 3D Angkor Wat that builds itself from nothing in the first seconds, under a clear headline, without making anyone wait.

## Goals

- Accurate plan and silhouette: faces west; outer gallery 187 × 215 m with colonnade and corner pavilions (not towers); second gallery 100 × 115 m; upper level ~60 m square on a stepped base with steep stairs; five towers in a quincunx; central tower 65 m (≈42 m above the upper level); causeway with balustrade, Terrace of Honour, two libraries, two reflecting pools; jungle and sugar palms.
- A short build motion that finishes in **about 5.5 seconds** (well under the owner's 7 s limit), then rests.
- Headline readable from the first second, in Khmer and English.
- After the build, visitors can drag to look around; on release the view glides back.
- Stays inside the minimal, few-colour KBI style (neutral stone; warmth comes from light, not paint).

## Non-goals

- Carved detail (apsaras, bas-reliefs), naga heads, the outer wall and west gate, the moat.
- Photo-real textures.
- The other homepage sections (See it work, AI, Solutions, Pricing, closing block) — each gets its own design.

## Anti-goals (a failure even if it technically works)

- Anything that looks wrong to a Cambodian eye: tower count, proportions, orientation.
- The headline waiting for the animation, or text that is hard to read over the scene.
- A homepage that becomes slow on mid-range Android phones on mobile data, or keeps draining battery after the build.

## Approaches considered

| | Approach | Trade-off | Decision |
|---|---|---|---|
| A | **Model it in code with three.js** from real proportions | ~150 KB gzipped library, no model file; every part animates on its own, so the tier-by-tier build is exact; any detail can be tuned. Carvings suggested by form only. | **Chosen** |
| B | Ready-made 3D scan of Angkor Wat | Most accurate, but 20–100 MB, licences usually forbid commercial use, and a scan is one solid piece — it cannot build up tier by tier. | Rejected |
| C | Pre-rendered video of the build | Same on every phone, but cannot react to mouse or drag and weighs more than the code. | Rejected (a still frame is used as the fallback poster) |

Headline layouts considered: **centred in the sky (chosen)**, left text with temple on the right, and a "story reveal" line during the build (rejected: the main message would wait ~5 s).

## The design (as decided with the owner)

### Scene

- **Style:** clean architectural model, flat-shaded, no textures. Warm sandstone `#d4c5ac` (walls), `#e0d3bd` (platforms), `#a8957a` (roofs), `#6b6052` (window recesses); muted greens for trees `#7f9470` / `#62775a`; ground `#cdc6a9`.
- **Light:** golden sun low in the north-east behind the temple; cool sky light in the shadows; warm light bouncing up from the ground; a soft fill from the viewer's side so the west face reads; stone darkens gently towards the ground so buildings sit in the scene. ACES tone mapping, exposure 1.08.
- **Sky:** blue at the top to warm peach at the horizon, warmer on the sun's side, a small sun disc left of the towers. The north pool reflects the temple.
- **Camera:** from the west edge of the north pool, held level from the first frame (vertical lines stay vertical — an architect's shift lens), horizon low.

### Motion — about 5.5 s, plays once

No aerial opening and no wall-by-wall build (the owner found that slow and unprofessional). The page opens straight on the hero shot.

| Time | Camera | What happens |
|---|---|---|
| 0–1 s | Hero shot, slightly further back and higher | The scene fades in from the dawn sky. The outer gallery, causeway, libraries, pools (with reflections), trees and palms are already there |
| 0.15–4.85 s | Slow push in towards the final framing (a small arc for depth) | The temple is laid **stone by stone, course by course**, like a construction time-lapse: a build front rises from just above the outer gallery to past the tip of the central tower (65 m). Blocks are 2.2 × 1.1 m in running bond; each is set at a slightly different moment, so the top edge is ragged like real work in progress; newly set stone is briefly lighter, then weathers to the normal colour. Second level → stepped upper level → the four corner towers finish → the central tower rises alone |
| 0.8–5.4 s | Settles | Dawn turns to sunrise: the sky warms, the golden key light comes up |

After ~5.5 s the scene rests; only a gentle mouse parallax remains.

- **Masonry:** faint joint lines show the block courses on every wall and tower (they fade out where they would be too dense to draw cleanly).
- **Implementation:** one uniform `uFront` (metres) drives a per-block test in the stone shader (discard when the block is not laid yet) and in a matching custom depth material, so shadows grow with the stone. Back faces seen through unfinished courses are drawn in the cut-stone colour (`#f2e1bd`), so nothing looks hollow. Trees and palms use a separate material that is always complete.

### Headline — centred in the sky

- Same words as today. The title still honours the CMS `hero` block override; Khmer comes from `lang/km.json` (existing keys).
- Frosted "New" pill with the KBI AI avatar → H1 → lead line → **Start free →** (solid ink) and **See it work ↓** (frosted). Header unchanged.
- Words rise out of a soft blur one after another, starting immediately, finished in ~1 s.
- **Composition rule:** the tip of the central tower sits just under the buttons; the horizon sits ~62% of the way down the remaining space; the reflection fills the bottom. It is computed from the measured height of the text, so Khmer/English and phone/desktop all fit.
- Typography: Plus Jakarta Sans 700, −0.035em; Khmer in Kantumruy Pro 700 with line-height 1.34 so vowel marks never clip.

### Drag to look around

- Available once the build has finished. Press and drag (mouse) or swipe sideways (touch; vertical swipes still scroll the page) to orbit the temple from a little higher up; vertical mouse drag tilts.
- The headline fades out while exploring. On release: a 1.6 s pause, then the view glides back the short way round and the headline returns.
- A small hint pill — "Drag to look around" / "អូសដើម្បីមើលជុំវិញ" — appears once after the build and disappears on the first drag. Cursor shows grab / grabbing.

## Fitting into the site (for the builder)

- **Files:** replace the SVG partial `site/partials/angkor.blade.php` with a canvas mount + poster; hero markup stays in `site/home.blade.php`; new modules under `resources/js/angkor/` loaded with a dynamic `import()` from an Alpine component `kbiAngkor` registered in `resources/js/app.js`; replace the `.hero-sky`, `.hero-angkor`, `.hero-announce*` rules in `resources/css/app.css`.
- **three.js:** npm `three@0.187.0`, pinned exactly; Vite splits it into its own chunk that only the homepage loads.
- **Loading:** a CSS sky gradient paints instantly and the text is server-rendered HTML, so nothing waits for 3D. If WebGL is missing, Save-Data is on, or the scene is not ready within 2.5 s, show the **poster** (a still of the finished temple, WebP, desktop and phone sizes) and skip the build. With reduced motion, show the finished temple at once.
- **Performance:** pixel ratio capped at 2 (desktop) / 1.5 (phones); shadow map 4096 / 2048; reflection texture at 0.6 / 0.5 of screen size; fewer trees on phones; the render loop stops after the build and only redraws on pointer move, drag or resize; paused when the hero is off-screen or the tab is hidden.
- **Replays:** the build plays on the first homepage view of a browser session; later views in the same session show the finished temple (still draggable).
- The existing scroll fade on the hero copy (`x-parallax`) stays.
- **Accessibility:** canvas and hint are `aria-hidden`; H1 and links are real HTML; focus rings unchanged; ink on sky ≥ 7:1, muted lead ≥ 4.5:1.
- **Reference implementation:** the approved preview (`angkor-preview/index.html`, kept in the session scratchpad) — port its geometry, timings, colours and drag behaviour as they are.

## Testing

- Feature tests: the existing `PagesTest` assertions (English and Khmer headline, security headers) keep passing; add assertions that `/` renders the hero canvas mount and the poster.
- `npm run build` succeeds, and the three.js chunk is not requested on other pages.
- Visual checks in Chrome: 1440×860, 1440×744, 390×844; English and Khmer; reduced motion; WebGL disabled (poster); drag and glide-back.

## Calls made without asking (owner to check)

1. The build plays once per browser session; coming back to the homepage in the same session shows the finished temple.
2. The small "Drag to look around" hint is kept — it is a hint, not a control. Remove it if unwanted.
3. Khmer hint wording "អូសដើម្បីមើលជុំវិញ" is a draft translation.
4. Slow phones or no WebGL get the still poster instead of the build.
5. The slow automatic camera drift is removed (battery); only mouse parallax remains.

## Left to the builder

Exact module split inside `resources/js/angkor/`, how the poster is rendered, and the tree count on phones.
