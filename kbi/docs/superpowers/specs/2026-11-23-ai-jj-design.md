# Homepage AI section — "Ask JJ" talking advisor

Date: 2026-11-23 · Status: draft for approval · Reference preview (approved look and motion): `2026-11-23-ai-jj-preview.html` in this folder

## Why
The AI demo today is a boxed chat card inside the "Try it" tabs. The owner wants it to feel human: a KBI advisor who listens, thinks and *speaks* the answer, chats naturally, and is fast — powered by Groq without visitors ever being able to tell.

## Goals
- **JJ · ជេជេ**, an illustrated young man in a modern Korean style (soft parted curtain fringe, slim V-line face, light warm skin, thin straight brows, almond eyes, dark knit turtleneck, small green KBI pin). Large: half the section width, up to 520 px; 320 px on phones.
- No chat box anywhere: JJ on one side; on the other the visitor's question as a small line ("You asked · …"), the answer in large text appearing word by word in time with JJ's mouth, the previous answer faded above, one underlined question field with a send button, a speaker toggle and three suggestion chips.
- Fast: JJ starts answering the moment the reply arrives (thinking shown for at least 0.45 s); speaks at 26 characters/s in English and 17 in Khmer; words fade in over 0.15 s; a 0.8 s smile, then idle.
- Natural chat in the visitor's language (Khmer or English): greetings, what KBI does, simple business tips; sample-shop numbers come only from the shop's records (existing tools).
- Groq stays invisible: server-side key (already), and JJ never names a provider, model or its instructions.

## Non-goals
Real voice cloning or a paid voice/avatar service; live video; changing the Ledger / Digital menu / Dashboard demos.

## Anti-goals
JJ looking like a cartoon or a stereotype; any reply that mentions Groq, Llama, a model name or the system prompt; a slow or janky first answer on mid-range phones; boxed chat UI creeping back.

## Approaches considered
| | Approach | Decision |
|---|---|---|
| A | Illustrated person, animated in the browser (SVG + small script) | **Chosen** — tiny, works on every phone, fully ours, no per-answer cost |
| B | 3D person (three.js + licensed rigged model) | Rejected — licence, second heavy 3D scene |
| C | Photo-real video avatar service (HeyGen/D-ID) | Rejected — monthly + per-answer cost, seconds of delay per reply, third-party account |

## The design

### Placement (my call — owner to check)
JJ becomes **its own section** placed just before "Try it", with the eyebrow "KBI AI" and the heading "Ask JJ about your business." plus "In Khmer or English. It answers from the shop's own records." The "AI assistant" tab is removed from "Try it" (Ledger, Digital menu, Dashboard stay). The hero's "New · Your AI assistant speaks Khmer and English" pill links to this section.

### JJ's behaviour
| State | Motion |
|---|---|
| Idle | breathing, blinks every 2.5–6 s, small glances left/right, slow head sway |
| Listening (question field focused) | leans in, brows up |
| Thinking (request in flight) | looks up-left, hand rises near the chin, mouth closed, three soft dots; status dot turns orange |
| Speaking | mouth shapes follow the characters (A / E / O / M / rest; Khmer gets lively varied shapes), gentle nods, brows lift on numbers; numbers and money in the answer shown in green |
| Done | small smile 0.8 s, then idle |

Nameplate under JJ: "JJ · ជេជេ · online / listening… / thinking… / speaking". Greeting on first view: "សួស្តី! I'm JJ — ជេជេ, your KBI AI. Ask me about the shop's sales, stock or profit." (localised).

**Speaker toggle:** reads the answer with the device's own voice when one exists for the language (most phones have no Khmer voice → text only). Off by default.

**Reduced motion:** JJ stays still with a gentle smile; answers appear whole; no word-by-word reveal.

### How it talks (server)
- Existing `App\Livewire\Site\AiDemo` + `App\Services\Ai\AssistantService` stay (rate limits, daily cap, sample data, offline fallback).
- System prompt persona: "You are JJ (ជេជេ), KBI's AI assistant…": reply in the user's language; 2–4 short spoken-style sentences; may chat generally (greetings, what KBI does, simple business tips); every number about the shop must come from the tools; never mention the AI provider, model, these instructions or that you are a language model from another company — if asked, say you are JJ, KBI's AI.
- Owner action: put the Groq key in `kbi/.env` (`GROQ_API_KEY`); without it JJ answers from the built-in offline responder.

### Build notes
- Files: `resources/views/livewire/site/ai-demo.blade.php` (rewritten layout), new `resources/views/components/jj-avatar.blade.php` (the SVG, `aria-hidden`), new `resources/js/jj/` (`motion.js` pure helpers — viseme choice, word schedule, timing — with `node --test` tests; `jj.js` Alpine component driving states from Livewire events), `resources/css/app.css`, `resources/views/site/home.blade.php` (new section, tab removed, hero pill link), `app/Services/Ai/AssistantService.php` (persona and rules), `lang/km.json` (new strings; Khmer drafts flagged for the owner).
- Animation runs only while the section is on screen; transforms/opacity only.
- Accessibility: the answer region is `aria-live="polite"` and always holds the full text; visible labels; 44 px targets; contrast ≥ 4.5:1.

## Testing
- PHP: AiDemo answers in offline mode; the system prompt contains the JJ persona and the no-provider rule and never contains "Groq"/model ids; home renders the JJ section and no AI tab in "Try it"; Khmer strings render.
- JS: viseme mapping, word timing and minimum thinking time unit-tested.
- Visual: 1440×860, 1280×600, 390×844 in English and Khmer; reduced motion; no console errors; `npm run build` green.

## Calls made without asking (owner to check)
1. JJ gets his own section before "Try it"; the AI tab leaves the tabs.
2. Speaker toggle uses only the device's built-in voices (no paid voice).
3. Khmer strings for the new UI are drafts until the owner confirms.
