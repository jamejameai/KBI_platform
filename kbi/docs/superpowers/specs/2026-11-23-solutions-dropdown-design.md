# Home "Solutions" — in-page drop-down (design)

Owner's request (2026-11-22): "All solutions" must not navigate to another page; it opens an in-page drop-down with modern, video-like motion. Owner (2026-11-23): "just make all of it directly make it more better and no mistake dont ask me." — built without a preview round.

## What the visitor sees
- The section keeps its heading and the four live scene cards. "All solutions →" becomes a disclosure button **All solutions ⌄** (`aria-expanded`, `aria-controls="all-solutions"`); the chevron turns as it opens.
- The panel slides open under the heading (height 0 → auto, 600 ms expo ease), then its content rises in.
- Inside, a **business-type switcher** shows what KBI's promise means for each type ("Choose your business type and KBI turns on the tools you need — and hides the ones you do not."):
  - Left: every business type from the database (`business_types`, sorted), as tabs. Phones: a horizontal row.
  - Right: "KBI turns on · {type}": the always-on core (Point of sale, Inventory, Expenses & debts, Reports) and the seven capability switches from `config('kbi.capabilities')`. The type's capabilities slide **on** (green = enabled), the rest dim **off**, one after another (70 ms wave).
  - "Start free with this setup →" links to `/register?type={key}`; registration preselects that type.
- **Video-like play:** while the panel is open and on screen, the active tab's hairline fills over 3.2 s, then the next type plays; it loops. Hover or keyboard focus inside pauses; choosing a type yourself stops auto-play for good.
- **Close** returns the panel to 0 height; it becomes `inert`.

## Rules
- Colour only for meaning: green only on "on" switches; everything else ink/gray.
- No JS: the panel shows open with the first type; the toggle is hidden.
- Reduced motion: no auto-play, no slide; switches change instantly; panel opens instantly.
- Tabs follow the ARIA tabs pattern (roving tabindex, arrows/Home/End).
- Khmer: type names from `name_km`; new strings in `lang/km.json` for the owner to confirm.

## Build
`resources/js/solutions/motion.js` (pure: `nextIndex`, `keyTarget`) + tests; `resources/js/solutions/solutions.js` (Alpine `kbiSolutions`); `resources/css/solutions.css`; home markup; `SiteController::home` passes `types`; `Register` reads `?type=`. Tests: PagesTest (drop-down markup, all types, Khmer), AuthTest (`?type=` preselects).
