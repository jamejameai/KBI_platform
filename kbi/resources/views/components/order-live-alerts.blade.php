@props(['canView' => false, 'canManage' => false])
@if ($canView)
<div
    x-data="kbiOrderAlerts({
        feedUrl: @js(route('app.orders.alerts')),
        csrf: @js(csrf_token()),
        canManage: @js($canManage),
    })"
    x-init="start()"
    class="fixed top-4 right-4 left-4 sm:left-auto sm:w-[390px] z-[65] pointer-events-none flex flex-col gap-2.5 no-print"
    aria-live="assertive"
>
    <template x-for="o in active" :key="o.id">
        <div
            x-transition:enter="transition ease-out duration-300"
            x-transition:enter-start="-translate-y-4 opacity-0 scale-95"
            x-transition:enter-end="translate-y-0 opacity-100 scale-100"
            x-transition:leave="transition ease-in duration-200"
            x-transition:leave-start="translate-y-0 opacity-100"
            x-transition:leave-end="-translate-y-3 opacity-0"
            class="pointer-events-auto relative overflow-hidden rounded-2xl bg-[#171A18] text-white shadow-[0_18px_48px_rgba(23,26,24,0.28)] ring-1 ring-white/10"
        >
            <div class="h-1 w-full bg-gradient-to-r from-[#4F9A58] via-[#A9D2B4] to-[#4F9A58]"></div>
            <div class="p-4 space-y-3">
                <div class="flex items-start gap-3">
                    <div class="relative grid place-items-center h-10 w-10 rounded-xl bg-white/10 text-[#A9D2B4] shrink-0">
                        {{ icon_svg('bell', 'h-5 w-5') }}
                        <span class="absolute -top-0.5 -right-0.5 h-2.5 w-2.5 rounded-full bg-[#4F9A58] ring-2 ring-[#171A18] animate-pulse"></span>
                    </div>
                    <div class="min-w-0 flex-1">
                        <div class="flex items-center gap-2 flex-wrap">
                            <span class="inline-flex items-center rounded-full bg-white/12 px-2 py-0.5 text-[11px] font-semibold tracking-wide text-[#A9D2B4]" x-text="o.channel_label"></span>
                            <span class="text-xs font-semibold tabular-nums text-white/80" x-text="o.display_number"></span>
                            <span class="ml-auto text-sm font-bold tabular-nums text-[#A9D2B4]" x-text="o.total_formatted"></span>
                        </div>
                        <p class="mt-1 text-[14px] font-semibold truncate text-white" x-text="o.customer + (o.fulfillment_label ? ' · ' + o.fulfillment_label : '')"></p>
                        <p class="text-xs text-white/70 truncate" x-text="o.summary"></p>
                    </div>
                    <button type="button" @click="dismiss(o.id)" class="text-white/50 hover:text-white p-1 -mr-1 -mt-1" aria-label="{{ __('Dismiss') }}">
                        {{ icon_svg('x', 'h-4 w-4') }}
                    </button>
                </div>

                <div class="flex items-center gap-2 pt-0.5">
                    <template x-if="canManage">
                        <button type="button" @click="accept(o)" :disabled="o._busy"
                                class="flex-1 h-9 rounded-xl bg-[#4F9A58] hover:bg-[#42854B] text-white text-xs font-semibold transition-colors disabled:opacity-60">
                            <span x-show="!o._busy">{{ __('Accept order') }}</span>
                            <span x-show="o._busy">{{ __('Accepting…') }}</span>
                        </button>
                    </template>
                    <a :href="o.url" wire:navigate @click="dismiss(o.id)"
                       class="h-9 px-3.5 inline-flex items-center justify-center rounded-xl bg-white/10 hover:bg-white/15 text-white text-xs font-semibold transition-colors">
                        {{ __('View') }}
                    </a>
                    <button type="button" @click="toggleSound()" :title="soundOn ? @js(__('Mute order sound')) : @js(__('Unmute order sound'))"
                            class="h-9 w-9 inline-flex items-center justify-center rounded-xl bg-white/8 hover:bg-white/15 text-white/80 transition-colors">
                        <span x-show="soundOn">{{ icon_svg('volume-2', 'h-4 w-4') }}</span>
                        <span x-show="!soundOn">{{ icon_svg('volume-x', 'h-4 w-4') }}</span>
                    </button>
                </div>
            </div>
        </div>
    </template>
</div>

<script>
    if (!window.__kbiOrderAlertsRegistered) {
        window.__kbiOrderAlertsRegistered = true;
        document.addEventListener('alpine:init', () => {
            Alpine.data('kbiOrderAlerts', (cfg) => ({
                ...cfg,
                active: [],
                seenIds: new Set(),
                initialized: false,
                timer: null,
                soundOn: localStorage.getItem('kbi_portal_order_sound') !== 'off',

                start() {
                    this.poll();
                    this.timer = setInterval(() => {
                        if (!document.hidden) this.poll();
                    }, 8000);
                    document.addEventListener('visibilitychange', () => {
                        if (!document.hidden) this.poll();
                    });
                },

                async poll() {
                    try {
                        const res = await fetch(this.feedUrl, { headers: { 'Accept': 'application/json' }, credentials: 'same-origin' });
                        if (!res.ok) return;
                        const data = await res.json();
                        const list = Array.isArray(data.orders) ? data.orders : [];
                        if (!this.initialized) {
                            list.forEach((o) => this.seenIds.add(o.id));
                            this.initialized = true;
                            return;
                        }
                        const fresh = list.filter((o) => !this.seenIds.has(o.id));
                        if (fresh.length > 0) {
                            fresh.forEach((o) => {
                                this.seenIds.add(o.id);
                                this.active.unshift({ ...o, _busy: false });
                            });
                            this.active = this.active.slice(0, 3);
                            if (this.soundOn) this.playChime();
                        }
                    } catch (e) {}
                },

                dismiss(id) {
                    this.active = this.active.filter((o) => o.id !== id);
                },

                async accept(order) {
                    order._busy = true;
                    try {
                        const res = await fetch(order.accept_url, {
                            method: 'POST',
                            headers: { 'Accept': 'application/json', 'X-CSRF-TOKEN': this.csrf },
                            credentials: 'same-origin',
                        });
                        if (res.ok) {
                            this.dismiss(order.id);
                            window.dispatchEvent(new CustomEvent('kbi-toast', { detail: { message: @js(__('Order accepted.')), type: 'success' } }));
                        }
                    } catch (e) {} finally {
                        order._busy = false;
                    }
                },

                toggleSound() {
                    this.soundOn = !this.soundOn;
                    localStorage.setItem('kbi_portal_order_sound', this.soundOn ? 'on' : 'off');
                    if (this.soundOn) this.playChime();
                },

                playChime() {
                    try {
                        const Ctx = window.AudioContext || window.webkitAudioContext;
                        if (!Ctx) return;
                        const ctx = new Ctx();
                        const now = ctx.currentTime;
                        const notes = [880, 1174.66, 1318.51];
                        notes.forEach((freq, i) => {
                            const osc = ctx.createOscillator();
                            const gain = ctx.createGain();
                            osc.type = 'sine';
                            osc.frequency.setValueAtTime(freq, now + i * 0.11);
                            gain.gain.setValueAtTime(0.001, now + i * 0.11);
                            gain.gain.exponentialRampToValueAtTime(0.18, now + i * 0.11 + 0.02);
                            gain.gain.exponentialRampToValueAtTime(0.0001, now + i * 0.11 + 0.35);
                            osc.connect(gain);
                            gain.connect(ctx.destination);
                            osc.start(now + i * 0.11);
                            osc.stop(now + i * 0.11 + 0.38);
                        });
                    } catch (e) {}
                },
            }));
        });
    }
</script>
@endif
