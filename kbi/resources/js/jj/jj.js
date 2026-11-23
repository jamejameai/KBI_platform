/*
 * JJ · ជេជេ — KBI's AI as a talking advisor (views/livewire/site/ai-demo.blade.php).
 * States: idle → listening (field focused) → thinking (question sent) → speaking (answer arrives)
 * → done (smile) → idle. The server answers and dispatches jj-answer / jj-error; this component
 * animates the SVG and reveals the words. Pure timing rules live in ./motion.js (unit tested).
 * Motion runs only while JJ is on screen; with reduced motion he stays still and answers appear whole.
 */
import { SMILE_MS, answerLang, isKhmer, isNumberWord, charsPerSecond, visemeFor, wordStarts, revealedCount, thinkRemaining } from './motion.js';

const MONEY = /[$៛]/;
const clamp = (x) => Math.min(1, Math.max(0, x));
const easeOut = (x) => 1 - (1 - x) ** 3;
const prefersReducedMotion = () => window.matchMedia('(prefers-reduced-motion: reduce)').matches;

/** Shows one answer as word spans (textContent only, never HTML) and returns the words with their offsets. */
function renderWords(el, text) {
    const fragment = document.createDocumentFragment();
    let at = 0;
    for (const word of wordStarts(text).words) {
        if (word.start > at) fragment.append(text.slice(at, word.start));
        const span = document.createElement('span');
        span.className = MONEY.test(word.text) ? 'jj-w is-money' : 'jj-w';
        span.textContent = word.text;
        fragment.append(span);
        at = word.start + word.text.length;
    }
    if (at < text.length) fragment.append(text.slice(at));
    el.classList.toggle('is-km', isKhmer(text));
    el.lang = answerLang(text);
    el.replaceChildren(fragment);
}

/** The word spans already in the answer (server-rendered greeting or renderWords) with their character offsets. */
function collectWords(el) {
    const words = [];
    let at = 0;
    for (const node of el.childNodes) {
        const text = node.textContent;
        if (node.nodeType === Node.ELEMENT_NODE && node.classList.contains('jj-w')) {
            words.push({ el: node, start: at, isNumber: isNumberWord(text) });
        }
        at += text.length;
    }
    return words;
}

function createJJ(root, refs) {
    const part = (name) => root.querySelector(`[data-jj="${name}"]`);
    const body = part('body'), head = part('head'), hand = part('hand');
    const eyes = [[part('eyeL'), 156], [part('eyeR'), 206]];
    const browL = part('browL'), browR = part('browR');
    const mouths = {};
    root.querySelectorAll('[data-jj="mouth"] [data-v]').forEach((el) => { mouths[el.dataset.v] = el; });
    const labels = JSON.parse(root.dataset.status || '{}');
    const askedLabel = root.dataset.askedLabel || '';
    const still = prefersReducedMotion();

    let state = 'idle', since = 0, t = 0, last = 0, frameId = 0, visible = false, greeted = false;
    let mouth = 'smile', glanceX = 0, glanceTo = 0, glanceAt = 3, blinkAt = 2.2, nod = 0;
    let speech = null;          // { text, cps, words, next, pos, emph }
    let pending = null;         // { question, startedAt, snapshot } while waiting for the server
    let speakTimer = 0, greetTimer = 0;
    let voiceOn = false;

    const showMouth = (v) => {
        if (v === mouth) return;
        for (const key in mouths) mouths[key].style.display = key === v ? '' : 'none';
        mouth = v;
    };

    const fieldFocused = () => document.activeElement?.id === 'jj-question';

    function setState(next) {
        state = next;
        since = t;
        const label = labels[next === 'done' ? 'idle' : next];
        if (label) refs.status.textContent = `· ${label}`;
        refs.dot.classList.toggle('is-thinking', next === 'thinking');
        refs.thinking.hidden = next !== 'thinking';
        if (still) showMouth('smile');
    }

    function stopVoice() {
        if ('speechSynthesis' in window) window.speechSynthesis.cancel();
    }

    function sayAloud(text) {
        if (!voiceOn || !('speechSynthesis' in window)) return;
        const lang = isKhmer(text) ? 'km' : 'en';
        const voice = window.speechSynthesis.getVoices().find((v) => v.lang.toLowerCase().startsWith(lang));
        if (!voice) return;   // device voices only; no voice for this language means JJ stays silent
        const utterance = new SpeechSynthesisUtterance(text);
        utterance.voice = voice;
        utterance.lang = voice.lang;
        stopVoice();
        window.speechSynthesis.speak(utterance);
    }

    /** Speaks whatever word spans are in the answer now. */
    function speakCurrent() {
        const el = refs.answer;
        const text = el.textContent;
        const words = collectWords(el);
        if (still) {
            speech = null;
            setState('idle');
            return;
        }
        el.classList.add('is-revealing');
        words.forEach((w) => w.el.classList.remove('on'));
        speech = { text, cps: charsPerSecond(text), words, next: 0, pos: -1, emph: false };
        setState('speaking');
    }

    function finishSpeech() {
        speech?.words.forEach((w) => w.el.classList.add('on'));
        speech = null;
        setState(still ? 'idle' : 'done');
    }

    /** Remembers what was on screen so a refused question can put it back. */
    function snapshot() {
        const copy = (el) => [...el.childNodes].map((n) => n.cloneNode(true));
        return { history: refs.history.textContent, asked: copy(refs.asked), answer: copy(refs.answer), km: refs.answer.classList.contains('is-km'), lang: refs.answer.lang };
    }

    function interrupt() {
        clearTimeout(speakTimer);
        clearTimeout(greetTimer);
        greeted = true;
        stopVoice();
        speech?.words.forEach((w) => w.el.classList.add('on'));
        speech = null;
    }

    function onAsk(question) {
        const q = question.trim();
        if (!q || pending) return;
        interrupt();
        const snap = snapshot();
        refs.history.textContent = refs.answer.textContent.trim();
        const strong = document.createElement('b');
        strong.textContent = q;
        strong.lang = answerLang(q);
        refs.asked.replaceChildren(`${askedLabel} · `, strong);
        refs.answer.replaceChildren();
        pending = { question: q, startedAt: performance.now(), snapshot: snap };
        setState('thinking');
    }

    function onAnswer(detail) {
        const text = String(detail?.text ?? '').trim();
        if (!text) return onError();
        const startedAt = pending?.startedAt ?? performance.now();
        pending = null;
        interrupt();
        speakTimer = setTimeout(() => {
            renderWords(refs.answer, text);
            speakCurrent();
            sayAloud(text);
        }, thinkRemaining(startedAt, performance.now()));
    }

    function onError() {
        if (!pending) return;
        const { snapshot: snap } = pending;
        pending = null;
        refs.history.textContent = snap.history;
        refs.asked.replaceChildren(...snap.asked);
        refs.answer.replaceChildren(...snap.answer);
        refs.answer.classList.toggle('is-km', snap.km);
        refs.answer.lang = snap.lang;
        refs.answer.querySelectorAll('.jj-w').forEach((w) => w.classList.add('on'));
        setState(fieldFocused() ? 'listening' : 'idle');
    }

    function frame(now) {
        const dt = Math.min(0.05, (now - last) / 1000);
        last = now;
        t += dt;
        const ts = t - since;
        const breath = Math.sin(t * 1.6) * 1.2;
        const lean = state === 'listening' ? 1 : 0;
        const think = state === 'thinking' ? easeOut(clamp(ts / 0.25)) : 0;
        const speaking = state === 'speaking';
        nod += ((speaking ? Math.sin(t * 7) * 1.6 : 0) - nod) * 0.2;
        const tilt = Math.sin(t * 0.5) * 1.5 - think * 5 + lean * 2 + nod * 0.4;
        body.setAttribute('transform', `translate(0 ${(-breath * 0.6 + lean * 2).toFixed(2)})`);
        head.setAttribute('transform', `translate(${(lean * 2).toFixed(2)} ${(-breath + lean * 4 + nod).toFixed(2)}) rotate(${tilt.toFixed(2)} 181 250)`);

        if (state === 'idle' && t > glanceAt) {
            glanceTo = [-3, 0, 3, 0][Math.floor(Math.random() * 4)];
            glanceAt = t + 2 + Math.random() * 3;
        }
        glanceX += ((state === 'thinking' ? -3.5 : state === 'idle' ? glanceTo : 0) - glanceX) * 0.15;
        const eyeY = -3 * think;
        let lid = 1;
        if (t > blinkAt) {
            const b = (t - blinkAt) / 0.14;
            lid = b < 1 ? Math.abs(1 - 2 * b) : 1;
            if (b >= 1) blinkAt = t + 2.5 + Math.random() * 3.5;
        }
        for (const [eye, cx] of eyes) {
            eye.setAttribute('transform', `translate(${glanceX.toFixed(2)} ${eyeY.toFixed(2)}) translate(${cx} 157) scale(1 ${Math.max(0.08, lid).toFixed(3)}) translate(${-cx} -157)`);
        }
        const browUp = lean * 3 + think * 4 + (speaking && speech?.emph ? 3 : 0);
        browL.setAttribute('transform', `translate(0 ${(-browUp).toFixed(2)})`);
        browR.setAttribute('transform', `translate(0 ${(-browUp - think * 2).toFixed(2)})`);
        hand.setAttribute('opacity', think.toFixed(3));
        hand.setAttribute('transform', `translate(0 ${((1 - think) * 40).toFixed(1)})`);

        if (speaking && speech) {
            const pos = Math.floor(ts * speech.cps);
            if (pos !== speech.pos) {
                speech.pos = pos;
                showMouth(pos < speech.text.length ? visemeFor(speech.text[pos]) : 'rest');
                const reached = revealedCount(speech.words, pos);
                while (speech.next < reached) {
                    const word = speech.words[speech.next++];
                    word.el.classList.add('on');
                    speech.emph = word.isNumber;
                }
            }
            if (pos > speech.text.length + 4) finishSpeech();
        } else if (state === 'done') {
            showMouth('smile');
            if (ts * 1000 > SMILE_MS) setState(fieldFocused() ? 'listening' : 'idle');
        } else {
            showMouth(state === 'thinking' ? 'M' : 'rest');
        }
        frameId = requestAnimationFrame(frame);
    }

    function setVisible(on) {
        visible = on;
        if (still) return;
        if (on && !frameId) {
            last = performance.now();
            frameId = requestAnimationFrame(frame);
        } else if (!on && frameId) {
            cancelAnimationFrame(frameId);
            frameId = 0;
        }
    }

    // The greeting is already on the page; with motion it stays hidden until JJ says it.
    if (!still) refs.answer.classList.add('is-revealing');
    setState('idle');

    const observer = new IntersectionObserver(([entry]) => {
        setVisible(entry.isIntersecting);
        if (!greeted && entry.intersectionRatio >= 0.35) {
            greeted = true;
            greetTimer = setTimeout(() => { if (state === 'idle' || state === 'listening') speakCurrent(); }, 300);
        }
    }, { threshold: [0, 0.35] });
    observer.observe(root);

    // Delegated from the root: Livewire re-renders the form, so listeners on its children would not survive.
    const onSubmit = (e) => {
        if (e.target.matches('.jj-ask')) onAsk(e.target.querySelector('input')?.value ?? '');
    };
    const onClick = (e) => {
        const chip = e.target.closest('[data-ask]');
        if (chip && !chip.disabled && !pending) {
            const form = root.querySelector('.jj-ask');
            const input = form.querySelector('input');
            input.value = chip.dataset.ask;
            input.dispatchEvent(new Event('input', { bubbles: true }));   // wire:model picks the question up
            form.requestSubmit();
            return;
        }
        const speaker = e.target.closest('.jj-speaker');
        if (speaker) {
            voiceOn = !voiceOn;
            speaker.setAttribute('aria-pressed', String(voiceOn));
            if (voiceOn) {
                if (state === 'speaking' && speech) sayAloud(speech.text);
            } else {
                stopVoice();
            }
        }
    };
    const onFocusIn = (e) => { if (e.target.id === 'jj-question' && state === 'idle') setState('listening'); };
    const onFocusOut = (e) => { if (e.target.id === 'jj-question' && state === 'listening') setState('idle'); };
    const answerHandler = (e) => onAnswer(e.detail);
    const errorHandler = () => onError();

    root.addEventListener('submit', onSubmit);
    root.addEventListener('click', onClick);
    root.addEventListener('focusin', onFocusIn);
    root.addEventListener('focusout', onFocusOut);
    window.addEventListener('jj-answer', answerHandler);
    window.addEventListener('jj-error', errorHandler);

    const speaker = root.querySelector('.jj-speaker');
    if (speaker && 'speechSynthesis' in window) speaker.hidden = false;

    return {
        destroy() {
            observer.disconnect();
            cancelAnimationFrame(frameId);
            clearTimeout(speakTimer);
            clearTimeout(greetTimer);
            stopVoice();
            root.removeEventListener('submit', onSubmit);
            root.removeEventListener('click', onClick);
            root.removeEventListener('focusin', onFocusIn);
            root.removeEventListener('focusout', onFocusOut);
            window.removeEventListener('jj-answer', answerHandler);
            window.removeEventListener('jj-error', errorHandler);
        },
    };
}

document.addEventListener('alpine:init', () => {
    window.Alpine.data('kbiJJ', () => {
        let jj = null;   // kept out of Alpine's reactive state: it changes every frame
        return {
            init() { jj = createJJ(this.$el, this.$refs); },
            destroy() { jj?.destroy(); },
        };
    });
});

// A request that fails outright (offline, server error) must not leave JJ thinking forever.
document.addEventListener('livewire:init', () => {
    window.Livewire.hook('request', ({ fail }) => {
        fail(() => window.dispatchEvent(new CustomEvent('jj-error', { detail: { message: '' } })));
    });
});
