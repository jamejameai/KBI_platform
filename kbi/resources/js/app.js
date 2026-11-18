/*
 * KBI client runtime. Alpine is provided by Livewire 3 — do not import it.
 * Motion: CSS transitions + Alpine x-transition; no animation library.
 */
document.documentElement.classList.add('js');

const reduceMotion = () => window.matchMedia('(prefers-reduced-motion: reduce)').matches;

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
