<div x-data="kbiMenu({
        menu: @js($menu), cur: @js($currency), storageKey: @js($cartKey), mode: @js($mode),
        fulfillments: @js($fulfillments), canOrder: @js($canOrder),
     })" class="min-h-screen pb-32">

    {{-- Header --}}
    <header class="bg-white">
        @if ($b->bannerUrl())
            <img src="{{ $b->bannerUrl() }}" alt="" class="h-36 sm:h-48 w-full object-cover" fetchpriority="high">
        @endif
        <div class="max-w-2xl mx-auto px-4 py-5 flex items-center gap-4">
            @if ($b->logoUrl())<img src="{{ $b->logoUrl() }}" alt="" class="h-14 w-14 rounded-2xl object-cover ring-1 ring-line">@endif
            <div class="min-w-0 flex-1">
                <h1 class="text-xl font-bold leading-tight">{{ $b->displayName() }}</h1>
                <p class="text-[13px] text-muted truncate">
                    @if ($table){{ __('Table :t', ['t' => $table->name]) }} · @endif
                    @if ($mode === 'online'){{ __('Online order') }} · @endif
                    {{ $b->address }}
                </p>
            </div>
            <x-lang-switch compact />
        </div>
        @if ($preview)
            <p class="bg-ink text-white text-center text-[13px] py-2">{{ __('Preview — this menu is not published yet. Customers cannot see it.') }}</p>
        @elseif (! $canOrder)
            <p class="bg-mist text-center text-[13px] py-2 text-muted">{{ __('Browsing only — ordering is not available right now.') }}</p>
        @endif
    </header>
    <nav class="sticky top-0 z-20 bg-white/95 backdrop-blur border-b border-line" aria-label="{{ __('Categories') }}">
        <div class="max-w-2xl mx-auto px-4 flex gap-2 overflow-x-auto py-2.5">
            @foreach ($cats as $c)
                <a href="#cat-{{ $c['id'] }}" @click="active = {{ $c['id'] }}" :class="active === {{ $c['id'] }} ? 'bg-ink text-white' : 'bg-mist text-ink'"
                   class="h-9 px-4 rounded-full text-sm font-medium whitespace-nowrap grid place-items-center transition-colors">{{ $c['name'] }}</a>
            @endforeach
        </div>
    </nav>

    {{-- Menu --}}
    <main class="max-w-2xl mx-auto px-4">
        @if ($menu->isEmpty())
            <p class="py-16 text-center text-muted">{{ __('The menu is being prepared. Please ask our staff.') }}</p>
        @endif
        @foreach ($cats as $c)
            <section id="cat-{{ $c['id'] }}" class="pt-6 scroll-mt-16" x-intersect.margin.-40%.0.-55%.0="active = {{ $c['id'] }}">
                <h2 class="text-lg font-bold mb-3">{{ $c['name'] }}</h2>
                <div class="card divide-hair">
                    @foreach ($menu->where('category', $c['id']) as $p)
                        <button type="button" @click="open({{ $p['id'] }})" @disabled(! $p['available'])
                                class="w-full flex gap-4 p-4 text-left transition-colors hover:bg-mist/50 active:bg-mist disabled:cursor-not-allowed first:rounded-t-[var(--radius-card)] last:rounded-b-[var(--radius-card)]">
                            <div class="flex-1 min-w-0">
                                <p class="font-semibold leading-snug {{ $p['available'] ? '' : 'text-muted' }}">{{ $p['name'] }}</p>
                                @if ($p['alt'])<p class="text-[13px] text-muted">{{ $p['alt'] }}</p>@endif
                                @if ($p['description'])<p class="mt-1 text-[13px] text-muted line-clamp-2">{{ $p['description'] }}</p>@endif
                                <p class="mt-2 font-semibold tabular-nums">
                                    @if ($p['available'])<span x-text="fmt({{ collect($p['variants'])->min('price') }})">{{ money(collect($p['variants'])->min('price'), $currency['code']) }}</span>{{ count($p['variants']) > 1 ? '+' : '' }}
                                    @else<span class="badge">{{ __('Sold out') }}</span>@endif
                                </p>
                            </div>
                            @if ($p['image'])
                                <img src="{{ $p['image'] }}" alt="" loading="lazy" decoding="async" width="96" height="96" class="h-24 w-24 rounded-xl object-cover bg-mist shrink-0 {{ $p['available'] ? '' : 'grayscale opacity-60' }}">
                            @endif
                        </button>
                    @endforeach
                </div>
            </section>
        @endforeach
        <footer class="py-10 text-center text-[13px] text-muted">
            @if ($b->phone)<a href="tel:{{ $b->phone }}" class="underline underline-offset-4">{{ $b->phone }}</a> · @endif
            {{ __('Powered by') }} <a href="{{ route('home') }}" class="font-semibold">KBI</a>
        </footer>
    </main>

    {{-- Cart bar --}}
    <div x-show="count() > 0 && canOrder" x-cloak x-transition.opacity class="fixed inset-x-0 bottom-0 z-30 p-4 pb-[max(1rem,env(safe-area-inset-bottom))]">
        <button type="button" @click="sheet = 'cart'" class="max-w-2xl mx-auto w-full btn btn-primary btn-lg !h-14 !rounded-2xl !justify-between shadow-[var(--shadow-pop)]">
            <span class="inline-flex items-center gap-2"><span class="grid place-items-center h-7 min-w-7 px-1.5 rounded-full bg-white text-ink text-sm tabular-nums" x-text="count()"></span>{{ __('View order') }}</span>
            <span class="tabular-nums" x-text="fmt(total())"></span>
        </button>
    </div>

    {{-- Sheets --}}
    <div x-show="sheet" x-cloak class="fixed inset-0 z-40" @keydown.escape.window="sheet = null">
        <div class="absolute inset-0 bg-ink/40" x-show="sheet" x-transition.opacity @click="sheet = null"></div>
        <div class="absolute inset-x-0 bottom-0 max-h-[92vh] overflow-y-auto bg-white rounded-t-[22px] sm:max-w-lg sm:mx-auto sm:bottom-6 sm:rounded-[22px]"
             x-show="sheet" x-trap.noscroll="sheet" role="dialog" aria-modal="true"
             x-transition:enter="transition ease-[var(--ease-out)] duration-300" x-transition:enter-start="translate-y-full sm:translate-y-6 sm:opacity-0"
             x-transition:leave="transition ease-[var(--ease-in)] duration-200" x-transition:leave-end="translate-y-full sm:opacity-0">

            {{-- Product --}}
            <template x-if="sheet === 'product' && product">
                <div>
                    <template x-if="product.image"><img :src="product.image" alt="" class="w-full aspect-[16/10] object-cover rounded-t-[22px]"></template>
                    <div class="p-5 space-y-5">
                        <div class="flex justify-between gap-3">
                            <div><h2 class="text-xl font-bold" x-text="product.name"></h2><p class="text-[13px] text-muted" x-text="product.alt"></p>
                                <p class="mt-2 text-[15px] text-muted" x-show="product.description" x-text="product.description"></p></div>
                            <button type="button" class="btn btn-ghost btn-icon shrink-0" @click="sheet = null" aria-label="{{ __('Close') }}">{{ icon_svg('x', 'h-5 w-5') }}</button>
                        </div>
                        <template x-if="product.variants.length > 1">
                            <fieldset><legend class="label">{{ __('Choose one') }}</legend>
                                <div class="space-y-2"><template x-for="v in product.variants" :key="v.id">
                                    <label class="flex items-center justify-between p-3.5 rounded-xl ring-1 ring-inset ring-line cursor-pointer has-[:checked]:ring-2 has-[:checked]:ring-ink">
                                        <span class="inline-flex items-center gap-3"><input type="radio" name="variant" :value="v.id" x-model.number="pick.variant" class="accent-ink h-4 w-4"><span x-text="v.name"></span></span>
                                        <span class="tabular-nums text-muted" x-text="fmt(v.price)"></span>
                                    </label></template></div>
                            </fieldset>
                        </template>
                        <template x-for="g in product.groups" :key="g.id">
                            <fieldset>
                                <legend class="label flex justify-between w-full"><span x-text="g.name"></span>
                                    <span class="font-normal text-muted text-[13px]" x-text="g.min > 0 ? @js(__('Required')) : (g.max > 1 ? @js(__('Up to')) + ' ' + g.max : @js(__('Optional')))"></span></legend>
                                <div class="flex flex-wrap gap-2"><template x-for="o in g.options" :key="o.id">
                                    <button type="button" @click="toggle(g, o)" :disabled="!o.available" :aria-pressed="pick.mods.includes(o.id)"
                                            :class="pick.mods.includes(o.id) ? 'bg-ink text-white ring-ink' : 'bg-white ring-line'"
                                            class="h-10 px-4 rounded-full ring-1 ring-inset text-sm font-medium transition-colors disabled:opacity-40 disabled:line-through">
                                        <span x-text="o.name"></span><span x-show="o.delta" x-text="' +' + fmt(o.delta)"></span>
                                    </button></template></div>
                            </fieldset>
                        </template>
                        <label class="block"><span class="label">{{ __('Special instructions') }}</span>
                            <input x-model="pick.note" maxlength="200" class="input" placeholder="{{ __('e.g. no onions, less spicy') }}"></label>
                        <div class="flex items-center gap-3">
                            <div class="flex items-center gap-1 rounded-full bg-mist p-1">
                                <button type="button" class="btn btn-ghost btn-icon !h-10 !w-10 !rounded-full" @click="pick.qty = Math.max(1, pick.qty - 1)" aria-label="{{ __('Decrease') }}">{{ icon_svg('minus', 'h-4 w-4') }}</button>
                                <span class="w-8 text-center font-semibold tabular-nums" x-text="pick.qty"></span>
                                <button type="button" class="btn btn-ghost btn-icon !h-10 !w-10 !rounded-full" @click="pick.qty = Math.min(99, pick.qty + 1)" aria-label="{{ __('Increase') }}">{{ icon_svg('plus', 'h-4 w-4') }}</button>
                            </div>
                            <button type="button" class="btn btn-primary btn-lg flex-1 !rounded-full" :disabled="!valid() || !canOrder" @click="add()">
                                <span x-text="canOrder ? @js(__('Add')) + ' · ' + fmt(lineTotal()) : @js(__('Ordering unavailable'))"></span>
                            </button>
                        </div>
                    </div>
                </div>
            </template>

            {{-- Cart & checkout --}}
            <template x-if="sheet === 'cart'">
                <form class="p-5 space-y-5" @submit.prevent="submit()">
                    <div class="flex items-center justify-between"><h2 class="text-xl font-bold">{{ __('Your order') }}</h2>
                        <button type="button" class="btn btn-ghost btn-icon" @click="sheet = null" aria-label="{{ __('Close') }}">{{ icon_svg('x', 'h-5 w-5') }}</button></div>
                    <ul class="divide-hair">
                        <template x-for="(l, i) in cart" :key="l.key">
                            <li class="py-3 flex gap-3">
                                <div class="flex-1 min-w-0"><p class="font-medium" x-text="l.name"></p><p class="text-[13px] text-muted" x-text="l.detail"></p>
                                    <p class="text-[13px]" x-show="l.note" x-text="'“' + l.note + '”'"></p></div>
                                <div class="flex items-center gap-1 h-9 rounded-full bg-mist px-1">
                                    <button type="button" class="h-7 w-7 grid place-items-center" @click="dec(i)" aria-label="{{ __('Decrease') }}">{{ icon_svg('minus', 'h-3.5 w-3.5') }}</button>
                                    <span class="w-6 text-center text-sm font-semibold tabular-nums" x-text="l.qty"></span>
                                    <button type="button" class="h-7 w-7 grid place-items-center" @click="l.qty = Math.min(99, l.qty + 1); save()" aria-label="{{ __('Increase') }}">{{ icon_svg('plus', 'h-3.5 w-3.5') }}</button>
                                </div>
                                <p class="w-20 text-right font-semibold tabular-nums" x-text="fmt(l.unit * l.qty)"></p>
                            </li>
                        </template>
                    </ul>
                    <template x-if="mode === 'online'">
                        <div class="space-y-3">
                            <div class="segmented w-full" role="radiogroup"><template x-for="f in fulfillments" :key="f">
                                <button type="button" class="flex-1" role="radio" :aria-selected="details.fulfillment === f" @click="details.fulfillment = f" x-text="labels[f]"></button></template></div>
                            <input x-model="details.name" class="input" placeholder="{{ __('Your name') }}" autocomplete="name" required aria-label="{{ __('Your name') }}">
                            <input x-model="details.phone" class="input" placeholder="{{ __('Phone number') }}" type="tel" autocomplete="tel" inputmode="tel" required aria-label="{{ __('Phone number') }}">
                            <input x-show="details.fulfillment === 'delivery'" x-model="details.address" class="input" placeholder="{{ __('Delivery address') }}" autocomplete="street-address" aria-label="{{ __('Delivery address') }}">
                        </div>
                    </template>
                    <template x-if="mode !== 'online'">
                        <input x-model="details.name" class="input" placeholder="{{ __('Your name (optional)') }}" autocomplete="name" aria-label="{{ __('Your name') }}">
                    </template>
                    <textarea x-model="details.note" class="input" rows="2" maxlength="500" placeholder="{{ __('Note for the shop (optional)') }}" aria-label="{{ __('Note') }}"></textarea>
                    <div class="rounded-xl bg-mist p-4 text-[15px]">
                        <div class="flex justify-between font-bold text-lg"><span>{{ __('Total') }}</span><span class="tabular-nums" x-text="fmt(total())"></span></div>
                        <p class="mt-1 text-[13px] text-muted">{{ $mode === 'online' ? __('Pay when you receive your order.') : __('Pay at the counter or to our staff.') }} {{ __('We accept: :m.', ['m' => implode(', ', $methods)]) }}</p>
                        <p class="mt-1 text-[12px] text-muted">{{ __('Final prices are confirmed by the shop.') }}</p>
                    </div>
                    <p class="error" x-show="error" x-text="error" role="alert"></p>
                    <button class="btn btn-primary btn-lg w-full !h-14 !rounded-2xl" :disabled="sending || !cart.length">
                        <span x-show="!sending">{{ __('Send order') }}</span>
                        <span x-show="sending" class="inline-flex items-center gap-2">{{ icon_svg('loader-circle', 'h-4 w-4 animate-spin') }} {{ __('Sending…') }}</span>
                    </button>
                </form>
            </template>
        </div>
    </div>
</div>

@script
<script>
    Alpine.data('kbiMenu', (cfg) => ({
        ...cfg, cart: [], sheet: null, product: null, active: null, sending: false, error: '',
        pick: { variant: null, mods: [], qty: 1, note: '' },
        details: { name: '', phone: '', address: '', note: '', fulfillment: cfg.fulfillments[0] ?? null },
        labels: { pickup: @js(__('Pickup')), delivery: @js(__('Delivery')), takeaway: @js(__('Takeaway')) },
        key: null,
        init() {
            try { this.cart = JSON.parse(localStorage.getItem(this.storageKey) || '[]'); } catch (e) { this.cart = []; }
            // Drop anything no longer on the menu (prices are re-checked by the server anyway).
            this.cart = this.cart.filter(l => this.menu.some(p => p.available && p.variants.some(v => v.id === l.variant_id)));
            try { this.key = sessionStorage.getItem(this.storageKey + ':key'); } catch (e) {}
            this.key ||= this.newKey();
        },
        newKey() {
            const k = Array.from(crypto.getRandomValues(new Uint8Array(16)), b => b.toString(16).padStart(2, '0')).join('');
            try { sessionStorage.setItem(this.storageKey + ':key', k); } catch (e) {}
            return k;
        },
        save() { try { localStorage.setItem(this.storageKey, JSON.stringify(this.cart)); } catch (e) {} },
        fmt(minor) {
            const n = (minor / Math.pow(10, this.cur.decimals)).toLocaleString('en-US', { minimumFractionDigits: this.cur.decimals, maximumFractionDigits: this.cur.decimals });
            return this.cur.after ? n + this.cur.symbol : this.cur.symbol + n;
        },
        open(id) {
            this.product = this.menu.find(p => p.id === id);
            if (!this.product || !this.product.available) return;
            this.pick = { variant: this.product.variants[0].id, qty: 1, note: '',
                mods: this.product.groups.flatMap(g => g.options.filter(o => o.default && o.available).map(o => o.id)) };
            this.sheet = 'product';
        },
        toggle(g, o) {
            const ids = g.options.map(x => x.id);
            if (this.pick.mods.includes(o.id)) { this.pick.mods = this.pick.mods.filter(x => x !== o.id); return; }
            const chosen = this.pick.mods.filter(x => ids.includes(x));
            if (g.max === 1) this.pick.mods = this.pick.mods.filter(x => !ids.includes(x));
            else if (chosen.length >= g.max) return;
            this.pick.mods.push(o.id);
        },
        valid() {
            return this.product && this.product.groups.every(g => {
                const c = this.pick.mods.filter(x => g.options.some(o => o.id === x)).length;
                return c >= g.min && c <= g.max;
            });
        },
        unitPrice() {
            const v = this.product.variants.find(v => v.id === this.pick.variant);
            const d = this.product.groups.flatMap(g => g.options).filter(o => this.pick.mods.includes(o.id)).reduce((s, o) => s + o.delta, 0);
            return (v?.price ?? 0) + d;
        },
        lineTotal() { return this.unitPrice() * this.pick.qty; },
        add() {
            const p = this.product, v = p.variants.find(v => v.id === this.pick.variant);
            const opts = p.groups.flatMap(g => g.options).filter(o => this.pick.mods.includes(o.id));
            const mods = [...this.pick.mods].sort((a, b) => a - b);
            const key = v.id + ':' + mods.join(',') + ':' + this.pick.note;
            const existing = this.cart.find(l => l.key === key);
            if (existing) existing.qty = Math.min(99, existing.qty + this.pick.qty);
            else this.cart.push({ key, variant_id: v.id, modifiers: mods, qty: this.pick.qty, note: this.pick.note, unit: this.unitPrice(),
                name: p.name, detail: [v.name, ...opts.map(o => o.name)].filter(Boolean).join(' · ') });
            this.save();
            this.sheet = null;
        },
        dec(i) { if (--this.cart[i].qty < 1) this.cart.splice(i, 1); this.save(); if (!this.cart.length) this.sheet = null; },
        count() { return this.cart.reduce((s, l) => s + l.qty, 0); },
        total() { return this.cart.reduce((s, l) => s + l.unit * l.qty, 0); },
        async submit() {
            if (this.sending) return;
            this.sending = true; this.error = '';
            try {
                const r = await this.$wire.placeOrder(
                    this.cart.map(l => ({ variant_id: l.variant_id, quantity: l.qty, modifiers: l.modifiers, note: l.note })), this.details, this.key);
                if (r && r.error) { this.error = r.error; return; }
                try { localStorage.removeItem(this.storageKey); sessionStorage.removeItem(this.storageKey + ':key'); } catch (e) {}
            } catch (e) {
                this.error = @js(__('Could not send your order. Check your connection and try again.'));
            } finally { this.sending = false; }
        },
    }));
</script>
@endscript
