<x-layouts.telegram :title="$b->displayName()">
    <div x-data="kbiTgShop({
            menu: @js($menu),
            cats: @js($cats),
            cur: @js($currency),
            storageKey: @js($cartKey),
            fulfillments: @js($fulfillments),
            canOrder: @js($canOrder),
            orderEndpoint: @js($orderEndpoint),
            statusBaseUrl: @js($statusBaseUrl),
            locale: @js(app()->getLocale()),
        })" class="min-h-screen pb-32">

        {{-- Storefront view --}}
        <div x-show="view === 'shop'">
            <header class="bg-white">
                @if ($b->bannerUrl())
                    <img src="{{ $b->bannerUrl() }}" alt="" class="h-36 sm:h-44 w-full object-cover" fetchpriority="high">
                @endif
                <div class="max-w-2xl mx-auto px-4 py-4 flex items-center gap-3.5">
                    @if ($b->logoUrl())
                        <img src="{{ $b->logoUrl() }}" alt="" class="h-14 w-14 rounded-2xl object-cover ring-1 ring-line shrink-0">
                    @else
                        <div class="h-14 w-14 rounded-2xl bg-ink text-white grid place-items-center text-xl font-bold shrink-0">
                            {{ mb_strtoupper(mb_substr($b->displayName(), 0, 1)) }}
                        </div>
                    @endif
                    <div class="min-w-0 flex-1">
                        <h1 class="text-xl font-bold leading-tight truncate">{{ $b->displayName() }}</h1>
                        @if ($b->address)
                            <p class="text-[13px] text-muted truncate">{{ $b->address }}</p>
                        @endif
                    </div>
                    <a href="{{ request()->fullUrlWithQuery(['lang' => app()->getLocale() === 'km' ? 'en' : 'km']) }}"
                       class="btn btn-ghost btn-sm !h-9 !px-3 text-xs shrink-0">
                        {{ app()->getLocale() === 'km' ? 'English' : 'ខ្មែរ' }}
                    </a>
                </div>

                @if ($miniApp?->welcomeMessage())
                    <div class="max-w-2xl mx-auto px-4 pb-3">
                        <p class="text-sm text-muted">{{ $miniApp->welcomeMessage() }}</p>
                    </div>
                @endif

                @if ($preview)
                    <p class="bg-ink text-white text-center text-[13px] py-2 px-4">{{ __('Preview — this Telegram Mini App is not published yet.') }}</p>
                @elseif (! $canOrder)
                    <p class="bg-mist text-center text-[13px] py-2 px-4 text-muted">{{ __('Browsing only — ordering is not available right now.') }}</p>
                @endif
            </header>

            {{-- Search & categories --}}
            <div class="sticky top-0 z-20 bg-white/95 backdrop-blur border-b border-line">
                <div class="max-w-2xl mx-auto px-4 pt-2.5 pb-2 space-y-2">
                    <div class="relative">
                        <span class="pointer-events-none absolute left-3.5 top-1/2 -translate-y-1/2 text-muted">{{ icon_svg('search', 'h-4 w-4') }}</span>
                        <input type="search" x-model="query" class="input !h-10 !pl-10" placeholder="{{ $isFoodOrCafe ? __('Search menu & products') : __('Search products') }}" aria-label="{{ __('Search products') }}">
                    </div>
                    @if ($hasCombinedCatalog)
                        <div class="grid grid-cols-3 gap-1 rounded-xl bg-mist p-1" role="tablist" aria-label="{{ __('Catalog filter') }}">
                            <button type="button" role="tab" @click="sourceFilter = 'all'; selectedCat = null"
                                    :aria-selected="sourceFilter === 'all'"
                                    :class="sourceFilter === 'all' ? 'bg-white text-ink shadow-xs font-semibold' : 'text-muted hover:text-ink'"
                                    class="h-8 rounded-lg text-xs transition-all">
                                {{ __('All') }}
                            </button>
                            <button type="button" role="tab" @click="sourceFilter = 'menu'; selectedCat = null"
                                    :aria-selected="sourceFilter === 'menu'"
                                    :class="sourceFilter === 'menu' ? 'bg-white text-ink shadow-xs font-semibold' : 'text-muted hover:text-ink'"
                                    class="h-8 rounded-lg text-xs transition-all">
                                {{ __('Digital menu') }}
                            </button>
                            <button type="button" role="tab" @click="sourceFilter = 'products'; selectedCat = null"
                                    :aria-selected="sourceFilter === 'products'"
                                    :class="sourceFilter === 'products' ? 'bg-white text-ink shadow-xs font-semibold' : 'text-muted hover:text-ink'"
                                    class="h-8 rounded-lg text-xs transition-all">
                                {{ __('Products') }}
                            </button>
                        </div>
                    @endif
                    @if (count($cats) > 1)
                        <nav class="flex gap-2 overflow-x-auto pb-1" aria-label="{{ __('Categories') }}">
                            <button type="button" @click="selectedCat = null"
                                    :class="selectedCat === null ? 'bg-ink text-white' : 'bg-mist text-ink'"
                                    class="h-8 px-3.5 rounded-full text-sm font-medium whitespace-nowrap transition-colors">
                                {{ __('All') }}
                            </button>
                            <template x-for="c in visibleCats()" :key="c.id">
                                <button type="button" @click="selectedCat = c.id"
                                        :class="selectedCat === c.id ? 'bg-ink text-white' : 'bg-mist text-ink'"
                                        class="h-8 px-3.5 rounded-full text-sm font-medium whitespace-nowrap transition-colors"
                                        x-text="c.name">
                                </button>
                            </template>
                        </nav>
                    @endif
                </div>
            </div>

            {{-- Recent order banner --}}
            <div x-show="recentOrder" x-cloak class="max-w-2xl mx-auto px-4 pt-3">
                <button type="button" @click="openOrderTracker(recentOrder.tracking_token)"
                        class="w-full card px-4 py-3 flex items-center justify-between gap-3 text-left hover:bg-white/80 transition-colors">
                    <span class="inline-flex items-center gap-2 text-sm font-medium">
                        {{ icon_svg('clock', 'h-4 w-4 text-muted') }}
                        <span>{{ __('Your last order') }} <strong x-text="recentOrder?.display_number"></strong></span>
                    </span>
                    <span class="text-xs font-medium text-muted">{{ __('View status') }} →</span>
                </button>
            </div>

            {{-- Product catalog --}}
            <main class="max-w-2xl mx-auto px-4">
                <template x-if="menu.length === 0">
                    <p class="py-16 text-center text-muted">{{ __('No products available yet.') }}</p>
                </template>

                <template x-if="menu.length > 0 && visibleSections().length === 0">
                    <p class="py-12 text-center text-muted">{{ __('No products match your search') }}</p>
                </template>

                <template x-for="sec in visibleSections()" :key="sec.id">
                    <section class="pt-5">
                        <h2 class="text-base font-bold mb-2.5" x-text="sec.name"></h2>
                        <div class="card divide-hair">
                            <template x-for="p in sec.items" :key="p.id">
                                <button type="button" @click="openProduct(p)" :disabled="!p.available"
                                        class="w-full flex gap-3.5 p-4 text-left transition-colors hover:bg-mist/50 active:bg-mist disabled:cursor-not-allowed first:rounded-t-[var(--radius-card)] last:rounded-b-[var(--radius-card)]">
                                    <div class="flex-1 min-w-0">
                                        <p class="font-semibold leading-snug" :class="!p.available && 'text-muted'" x-text="p.name"></p>
                                        <p class="text-[13px] text-muted" x-show="p.alt" x-text="p.alt"></p>
                                        <p class="mt-1 text-[13px] text-muted line-clamp-2" x-show="p.description" x-text="p.description"></p>
                                        <div class="mt-2 flex items-center gap-2">
                                            <template x-if="p.available">
                                                <p class="font-semibold tabular-nums">
                                                    <span x-text="fmt(minPrice(p))"></span><span x-show="p.variants.length > 1">+</span>
                                                </p>
                                            </template>
                                            <template x-if="!p.available">
                                                <span class="badge">{{ __('Sold out') }}</span>
                                            </template>
                                            @if ($hasCombinedCatalog)
                                                <span x-show="sourceFilter === 'all'"
                                                      class="inline-flex items-center rounded-full bg-mist px-2 py-0.5 text-[11px] font-medium text-muted"
                                                      x-text="p.on_menu ? @js(__('Menu')) : @js(__('Product'))"></span>
                                            @endif
                                            <span x-show="qtyInCart(p.id) > 0"
                                                  class="inline-flex items-center justify-center h-5 min-w-5 px-1.5 rounded-full bg-ink text-white text-xs font-semibold tabular-nums"
                                                  x-text="qtyInCart(p.id)"></span>
                                        </div>
                                    </div>
                                    <template x-if="p.image">
                                        <img :src="p.image" alt="" loading="lazy" decoding="async" width="88" height="88"
                                             class="h-22 w-22 rounded-xl object-cover bg-mist shrink-0" :class="!p.available && 'grayscale opacity-60'">
                                    </template>
                                </button>
                            </template>
                        </div>
                    </section>
                </template>

                <footer class="py-8 text-center text-[13px] text-muted">
                    @if ($b->phone)<a href="tel:{{ $b->phone }}" class="underline underline-offset-4">{{ $b->phone }}</a> · @endif
                    {{ __('Powered by') }} <span class="font-semibold text-ink">KBI</span>
                </footer>
            </main>

            {{-- Floating cart bar --}}
            <div x-show="count() > 0 && canOrder" x-cloak x-transition.opacity
                 class="fixed inset-x-0 bottom-0 z-30 p-4 pb-[max(1rem,env(safe-area-inset-bottom))]">
                <button type="button" @click="sheet = 'cart'"
                        class="max-w-2xl mx-auto w-full btn btn-primary btn-lg !h-14 !rounded-2xl !justify-between shadow-[var(--shadow-pop)]">
                    <span class="inline-flex items-center gap-2">
                        <span class="grid place-items-center h-7 min-w-7 px-1.5 rounded-full bg-white text-ink text-sm tabular-nums" x-text="count()"></span>
                        <span>{{ __('View order') }}</span>
                    </span>
                    <span class="tabular-nums" x-text="fmt(total())"></span>
                </button>
            </div>
        </div>

        {{-- Live order status view inside Mini App --}}
        <div x-show="view === 'order' && activeOrder" x-cloak class="max-w-lg mx-auto px-4 py-6 space-y-4">
            <div class="text-center space-y-1">
                @if ($b->logoUrl())
                    <img src="{{ $b->logoUrl() }}" alt="" class="h-14 w-14 rounded-2xl object-cover mx-auto mb-2 ring-1 ring-line">
                @endif
                <p class="text-sm text-muted">{{ $b->displayName() }}</p>
                <h1 class="text-3xl font-bold tabular-nums">{{ __('Order') }} <span x-text="activeOrder?.display_number"></span></h1>
                <p class="text-sm text-muted" x-text="activeOrder?.fulfillment_label"></p>
            </div>

            <section class="card card-pad" aria-live="polite">
                <template x-if="activeOrder && (activeOrder.status === 'rejected' || activeOrder.status === 'cancelled')">
                    <div class="text-center space-y-1">
                        <p class="text-lg font-semibold text-negative" x-text="activeOrder.status_label"></p>
                        <p class="text-sm text-muted">{{ __('Please ask our staff for help.') }}</p>
                    </div>
                </template>
                <template x-if="activeOrder && !activeOrder.tracking_enabled && activeOrder.status !== 'rejected' && activeOrder.status !== 'cancelled'">
                    <p class="text-center text-lg font-semibold">{{ __('Thank you! Your order was received.') }}</p>
                </template>
                <template x-if="activeOrder && activeOrder.tracking_enabled && activeOrder.status !== 'rejected' && activeOrder.status !== 'cancelled'">
                    <div>
                        <p class="text-base font-semibold text-center mb-4" x-text="activeOrder.customer_headline"></p>
                        <ol class="space-y-3.5">
                            <template x-for="(step, idx) in (activeOrder.steps || orderSteps)" :key="step.key">
                                <li class="flex items-center gap-3">
                                    <span class="grid place-items-center h-6 w-6 rounded-full shrink-0"
                                          :class="idx < activeOrder.status_rank ? 'bg-ink text-white' : (idx === activeOrder.status_rank ? 'bg-positive/15 text-positive ring-1 ring-positive/40' : 'bg-mist text-gray')">
                                        <template x-if="idx < activeOrder.status_rank">{{ icon_svg('check', 'h-3.5 w-3.5') }}</template>
                                        <template x-if="idx === activeOrder.status_rank"><span class="h-2 w-2 rounded-full bg-positive animate-pulse"></span></template>
                                    </span>
                                    <span class="text-sm" :class="idx <= activeOrder.status_rank ? 'font-medium text-ink' : 'text-muted'" x-text="step.label"></span>
                                </li>
                            </template>
                        </ol>
                        <p x-show="activeOrder.is_open" class="mt-4 text-xs text-muted text-center">{{ __('Updates automatically.') }}</p>
                    </div>
                </template>
            </section>

            <section class="card">
                <ul class="divide-hair">
                    <template x-for="(it, i) in (activeOrder?.items || [])" :key="i">
                        <li class="px-5 py-3 flex gap-3 text-[15px]">
                            <span class="font-semibold tabular-nums" x-text="it.quantity + '×'"></span>
                            <span class="flex-1">
                                <span x-text="it.name"></span>
                                <span x-show="it.modifiers?.length" class="block text-xs text-muted" x-text="it.modifiers.join(' · ')"></span>
                            </span>
                            <span class="tabular-nums" x-text="it.line_total_formatted"></span>
                        </li>
                    </template>
                </ul>
                <div class="px-5 py-4 border-t border-line flex justify-between font-bold text-lg">
                    <span>{{ __('Total') }}</span>
                    <span class="tabular-nums" x-text="activeOrder?.total_formatted"></span>
                </div>
            </section>

            <p class="text-center text-xs text-muted">
                {{ __('Payment') }}: <span x-text="activeOrder?.payment_status_label"></span>
            </p>

            <div class="pt-1">
                <button type="button" class="btn btn-secondary w-full" @click="backToShop()">
                    {{ __('Order more') }}
                </button>
            </div>
        </div>

        {{-- Bottom sheets (Product & Cart) --}}
        <div x-show="sheet" x-cloak class="fixed inset-0 z-40" @keydown.escape.window="sheet = null">
            <div class="absolute inset-0 bg-ink/40" x-show="sheet" x-transition.opacity @click="sheet = null"></div>
            <div class="absolute inset-x-0 bottom-0 max-h-[92vh] overflow-y-auto bg-white rounded-t-[22px] sm:max-w-lg sm:mx-auto sm:bottom-6 sm:rounded-[22px]"
                 x-show="sheet" role="dialog" aria-modal="true"
                 x-transition:enter="transition ease-[var(--ease-out)] duration-300" x-transition:enter-start="translate-y-full sm:translate-y-6 sm:opacity-0"
                 x-transition:leave="transition ease-[var(--ease-in)] duration-200" x-transition:leave-end="translate-y-full sm:opacity-0">

                {{-- Product sheet --}}
                <template x-if="sheet === 'product' && product">
                    <div>
                        <template x-if="product.image">
                            <img :src="product.image" alt="" class="w-full aspect-[16/10] object-cover rounded-t-[22px]">
                        </template>
                        <div class="p-5 space-y-5">
                            <div class="flex justify-between gap-3">
                                <div>
                                    <h2 class="text-xl font-bold" x-text="product.name"></h2>
                                    <p class="text-[13px] text-muted" x-show="product.alt" x-text="product.alt"></p>
                                    <p class="mt-2 text-sm text-muted" x-show="product.description" x-text="product.description"></p>
                                </div>
                                <button type="button" class="btn btn-ghost btn-icon shrink-0" @click="sheet = null" aria-label="{{ __('Close') }}">{{ icon_svg('x', 'h-5 w-5') }}</button>
                            </div>

                            <template x-if="product.variants.length > 1">
                                <fieldset>
                                    <legend class="label">{{ __('Choose one') }}</legend>
                                    <div class="space-y-2">
                                        <template x-for="v in product.variants" :key="v.id">
                                            <label class="flex items-center justify-between p-3.5 rounded-xl ring-1 ring-inset ring-line cursor-pointer has-[:checked]:ring-2 has-[:checked]:ring-ink">
                                                <span class="inline-flex items-center gap-3">
                                                    <input type="radio" name="tg_variant" :value="v.id" x-model.number="pick.variant" class="accent-ink h-4 w-4">
                                                    <span x-text="v.name"></span>
                                                </span>
                                                <span class="tabular-nums text-muted" x-text="fmt(v.price)"></span>
                                            </label>
                                        </template>
                                    </div>
                                </fieldset>
                            </template>

                            <template x-for="g in product.groups" :key="g.id">
                                <fieldset>
                                    <legend class="label flex justify-between w-full">
                                        <span x-text="g.name"></span>
                                        <span class="font-normal text-muted text-xs"
                                              x-text="g.min > 0 ? @js(__('Required')) : (g.max > 1 ? @js(__('Up to')) + ' ' + g.max : @js(__('Optional')))"></span>
                                    </legend>
                                    <div class="flex flex-wrap gap-2">
                                        <template x-for="o in g.options" :key="o.id">
                                            <button type="button" @click="toggleMod(g, o)" :disabled="!o.available" :aria-pressed="pick.mods.includes(o.id)"
                                                    :class="pick.mods.includes(o.id) ? 'bg-ink text-white ring-ink' : 'bg-white ring-line'"
                                                    class="h-10 px-4 rounded-full ring-1 ring-inset text-sm font-medium transition-colors disabled:opacity-40 disabled:line-through">
                                                <span x-text="o.name"></span><span x-show="o.delta" x-text="' +' + fmt(o.delta)"></span>
                                            </button>
                                        </template>
                                    </div>
                                </fieldset>
                            </template>

                            <label class="block">
                                <span class="label">{{ __('Special instructions') }}</span>
                                <input x-model="pick.note" maxlength="200" class="input" placeholder="{{ __('e.g. no onions, less spicy') }}">
                            </label>

                            <div class="flex items-center gap-3 pb-[env(safe-area-inset-bottom)]">
                                <div class="flex items-center gap-1 rounded-full bg-mist p-1">
                                    <button type="button" class="btn btn-ghost btn-icon !h-10 !w-10 !rounded-full" @click="pick.qty = Math.max(1, pick.qty - 1)" aria-label="{{ __('Decrease') }}">{{ icon_svg('minus', 'h-4 w-4') }}</button>
                                    <span class="w-8 text-center font-semibold tabular-nums" x-text="pick.qty"></span>
                                    <button type="button" class="btn btn-ghost btn-icon !h-10 !w-10 !rounded-full" @click="pick.qty = Math.min(99, pick.qty + 1)" aria-label="{{ __('Increase') }}">{{ icon_svg('plus', 'h-4 w-4') }}</button>
                                </div>
                                <button type="button" class="btn btn-primary btn-lg flex-1 !rounded-full" :disabled="!validPick() || !canOrder" @click="addToCart()">
                                    <span x-text="canOrder ? @js(__('Add')) + ' · ' + fmt(lineTotal()) : @js(__('Ordering unavailable'))"></span>
                                </button>
                            </div>
                        </div>
                    </div>
                </template>

                {{-- Cart & Checkout sheet --}}
                <template x-if="sheet === 'cart'">
                    <form class="p-5 space-y-4 pb-[max(1.25rem,env(safe-area-inset-bottom))]" @submit.prevent="submitOrder()">
                        <div class="flex items-center justify-between">
                            <h2 class="text-xl font-bold">{{ __('Your order') }}</h2>
                            <button type="button" class="btn btn-ghost btn-icon" @click="sheet = null" aria-label="{{ __('Close') }}">{{ icon_svg('x', 'h-5 w-5') }}</button>
                        </div>

                        <ul class="divide-hair">
                            <template x-for="(l, i) in cart" :key="l.key">
                                <li class="py-3 flex gap-3 items-center">
                                    <div class="flex-1 min-w-0">
                                        <p class="font-medium truncate" x-text="l.name"></p>
                                        <p class="text-xs text-muted" x-show="l.detail" x-text="l.detail"></p>
                                        <p class="text-xs" x-show="l.note" x-text="'“' + l.note + '”'"></p>
                                    </div>
                                    <div class="flex items-center gap-1 h-9 rounded-full bg-mist px-1">
                                        <button type="button" class="h-7 w-7 grid place-items-center" @click="decCart(i)" aria-label="{{ __('Decrease') }}">{{ icon_svg('minus', 'h-3.5 w-3.5') }}</button>
                                        <span class="w-6 text-center text-sm font-semibold tabular-nums" x-text="l.qty"></span>
                                        <button type="button" class="h-7 w-7 grid place-items-center" @click="l.qty = Math.min(99, l.qty + 1); saveCart()" aria-label="{{ __('Increase') }}">{{ icon_svg('plus', 'h-3.5 w-3.5') }}</button>
                                    </div>
                                    <p class="w-20 text-right font-semibold tabular-nums" x-text="fmt(l.unit * l.qty)"></p>
                                </li>
                            </template>
                        </ul>

                        <div class="space-y-3">
                            <div class="segmented w-full" role="radiogroup" x-show="fulfillments.length > 1">
                                <template x-for="f in fulfillments" :key="f">
                                    <button type="button" class="flex-1" role="radio" :aria-selected="details.fulfillment === f"
                                            @click="details.fulfillment = f" x-text="labels[f]"></button>
                                </template>
                            </div>
                            <input x-model="details.name" class="input" placeholder="{{ __('Your name') }}" autocomplete="name" required aria-label="{{ __('Your name') }}">
                            <input x-model="details.phone" class="input" placeholder="{{ __('Phone number') }}" type="tel" autocomplete="tel" inputmode="tel" required aria-label="{{ __('Phone number') }}">
                            <input x-show="details.fulfillment === 'delivery'" x-model="details.address" class="input"
                                   :required="details.fulfillment === 'delivery'" placeholder="{{ __('Delivery address') }}" autocomplete="street-address" aria-label="{{ __('Delivery address') }}">
                            <textarea x-model="details.note" class="input" rows="2" maxlength="500" placeholder="{{ __('Note for the shop (optional)') }}" aria-label="{{ __('Note') }}"></textarea>
                        </div>

                        <div class="rounded-xl bg-mist p-4 text-[15px]">
                            <div class="flex justify-between font-bold text-lg">
                                <span>{{ __('Total') }}</span>
                                <span class="tabular-nums" x-text="fmt(total())"></span>
                            </div>
                            <p class="mt-1 text-xs text-muted">{{ __('Pay when you receive your order.') }} {{ __('We accept: :m.', ['m' => implode(', ', $methods)]) }}</p>
                            <p class="mt-1 text-xs text-muted">{{ __('Final prices are confirmed by the shop.') }}</p>
                        </div>

                        <p class="error" x-show="error" x-text="error" role="alert"></p>

                        <button class="btn btn-primary btn-lg w-full !h-14 !rounded-2xl" :disabled="sending || !cart.length">
                            <span x-show="!sending">{{ __('Place order') }} · <span class="tabular-nums" x-text="fmt(total())"></span></span>
                            <span x-show="sending" class="inline-flex items-center gap-2">{{ icon_svg('loader-circle', 'h-4 w-4 animate-spin') }} {{ __('Sending…') }}</span>
                        </button>
                    </form>
                </template>
            </div>
        </div>
    </div>

    <script>
        document.addEventListener('alpine:init', () => {
            Alpine.data('kbiTgShop', (cfg) => ({
                ...cfg,
                view: 'shop',
                query: '',
                sourceFilter: 'all',
                selectedCat: null,
                cart: [],
                sheet: null,
                product: null,
                sending: false,
                error: '',
                key: null,
                activeOrder: null,
                recentOrder: null,
                pollTimer: null,
                pick: { variant: null, mods: [], qty: 1, note: '' },
                details: {
                    name: '',
                    phone: '',
                    address: '',
                    note: '',
                    fulfillment: cfg.fulfillments[0] ?? 'pickup',
                },
                labels: {
                    pickup: @js(__('Pickup')),
                    delivery: @js(__('Delivery')),
                    takeaway: @js(__('Takeaway')),
                },
                orderSteps: [
                    { key: 'new', label: @js(__('Received')) },
                    { key: 'accepted', label: @js(__('Accepted')) },
                    { key: 'preparing', label: @js(__('Preparing')) },
                    { key: 'ready', label: @js(__('Ready')) },
                    { key: 'completed', label: @js(__('Completed')) },
                ],

                init() {
                    try { this.cart = JSON.parse(localStorage.getItem(this.storageKey) || '[]'); } catch (e) { this.cart = []; }
                    this.cart = this.cart.filter((l) => this.menu.some((p) => p.available && p.variants.some((v) => v.id === l.variant_id)));
                    try { this.key = sessionStorage.getItem(this.storageKey + ':key'); } catch (e) {}
                    this.key ||= this.newKey();

                    try {
                        const savedProfile = JSON.parse(localStorage.getItem('kbi-tg-customer') || '{}');
                        if (savedProfile.name) this.details.name = savedProfile.name;
                        if (savedProfile.phone) this.details.phone = savedProfile.phone;
                        if (savedProfile.address) this.details.address = savedProfile.address;
                    } catch (e) {}

                    const tgUser = window.Telegram?.WebApp?.initDataUnsafe?.user;
                    if (tgUser && !this.details.name) {
                        const full = [tgUser.first_name, tgUser.last_name].filter(Boolean).join(' ').trim();
                        if (full) this.details.name = full;
                    }

                    try {
                        const last = JSON.parse(localStorage.getItem(this.storageKey + ':last') || 'null');
                        if (last && last.tracking_token && Date.now() - (last.at || 0) < 12 * 3600 * 1000) {
                            this.recentOrder = last;
                        }
                    } catch (e) {}
                },

                haptic(style = 'light') {
                    try { window.Telegram?.WebApp?.HapticFeedback?.impactOccurred(style); } catch (e) {}
                },

                newKey() {
                    const k = Array.from(crypto.getRandomValues(new Uint8Array(16)), (b) => b.toString(16).padStart(2, '0')).join('');
                    try { sessionStorage.setItem(this.storageKey + ':key', k); } catch (e) {}
                    return k;
                },

                saveCart() {
                    try { localStorage.setItem(this.storageKey, JSON.stringify(this.cart)); } catch (e) {}
                },

                fmt(minor) {
                    const n = (minor / Math.pow(10, this.cur.decimals)).toLocaleString('en-US', {
                        minimumFractionDigits: this.cur.decimals,
                        maximumFractionDigits: this.cur.decimals,
                    });
                    return this.cur.after ? n + this.cur.symbol : this.cur.symbol + n;
                },

                minPrice(p) {
                    return Math.min(...p.variants.map((v) => v.price));
                },

                matchesSource(p) {
                    if (this.sourceFilter === 'menu') return !!p.on_menu;
                    if (this.sourceFilter === 'products') return !p.on_menu;
                    return true;
                },

                visibleCats() {
                    return this.cats.filter((c) => this.menu.some((p) => p.category === c.id && this.matchesSource(p)));
                },

                visibleSections() {
                    const q = this.query.trim().toLowerCase();
                    const matches = (p) => this.matchesSource(p)
                        && (!q || [p.name, p.alt, p.description].some((s) => (s || '').toLowerCase().includes(q)));
                    return this.cats
                        .filter((c) => this.selectedCat === null || this.selectedCat === c.id)
                        .map((c) => ({ ...c, items: this.menu.filter((p) => p.category === c.id && matches(p)) }))
                        .filter((s) => s.items.length > 0);
                },

                qtyInCart(productId) {
                    const p = this.menu.find((x) => x.id === productId);
                    if (!p) return 0;
                    const ids = p.variants.map((v) => v.id);
                    return this.cart.filter((l) => ids.includes(l.variant_id)).reduce((s, l) => s + l.qty, 0);
                },

                openProduct(p) {
                    if (!p || !p.available) return;
                    this.product = p;
                    this.pick = {
                        variant: p.variants[0].id,
                        qty: 1,
                        note: '',
                        mods: p.groups.flatMap((g) => g.options.filter((o) => o.default && o.available).map((o) => o.id)),
                    };
                    this.sheet = 'product';
                    this.haptic('light');
                },

                toggleMod(g, o) {
                    const ids = g.options.map((x) => x.id);
                    if (this.pick.mods.includes(o.id)) {
                        this.pick.mods = this.pick.mods.filter((x) => x !== o.id);
                        return;
                    }
                    const chosen = this.pick.mods.filter((x) => ids.includes(x));
                    if (g.max === 1) this.pick.mods = this.pick.mods.filter((x) => !ids.includes(x));
                    else if (chosen.length >= g.max) return;
                    this.pick.mods.push(o.id);
                },

                validPick() {
                    return this.product && this.product.groups.every((g) => {
                        const c = this.pick.mods.filter((x) => g.options.some((o) => o.id === x)).length;
                        return c >= g.min && c <= g.max;
                    });
                },

                unitPrice() {
                    const v = this.product.variants.find((v) => v.id === this.pick.variant);
                    const d = this.product.groups.flatMap((g) => g.options)
                        .filter((o) => this.pick.mods.includes(o.id))
                        .reduce((s, o) => s + o.delta, 0);
                    return (v?.price ?? 0) + d;
                },

                lineTotal() {
                    return this.unitPrice() * this.pick.qty;
                },

                addToCart() {
                    const p = this.product;
                    const v = p.variants.find((x) => x.id === this.pick.variant);
                    const opts = p.groups.flatMap((g) => g.options).filter((o) => this.pick.mods.includes(o.id));
                    const mods = [...this.pick.mods].sort((a, b) => a - b);
                    const key = v.id + ':' + mods.join(',') + ':' + this.pick.note;
                    const existing = this.cart.find((l) => l.key === key);
                    if (existing) existing.qty = Math.min(99, existing.qty + this.pick.qty);
                    else {
                        this.cart.push({
                            key,
                            variant_id: v.id,
                            modifiers: mods,
                            qty: this.pick.qty,
                            note: this.pick.note,
                            unit: this.unitPrice(),
                            name: p.name,
                            detail: [v.name, ...opts.map((o) => o.name)].filter(Boolean).join(' · '),
                        });
                    }
                    this.saveCart();
                    this.sheet = null;
                    this.haptic('medium');
                },

                decCart(i) {
                    if (--this.cart[i].qty < 1) this.cart.splice(i, 1);
                    this.saveCart();
                    if (!this.cart.length) this.sheet = null;
                },

                count() {
                    return this.cart.reduce((s, l) => s + l.qty, 0);
                },

                total() {
                    return this.cart.reduce((s, l) => s + l.unit * l.qty, 0);
                },

                async submitOrder() {
                    if (this.sending || !this.cart.length) return;
                    this.sending = true;
                    this.error = '';
                    try {
                        const res = await fetch(this.orderEndpoint, {
                            method: 'POST',
                            headers: { 'Content-Type': 'application/json', 'Accept': 'application/json' },
                            body: JSON.stringify({
                                items: this.cart.map((l) => ({
                                    variant_id: l.variant_id,
                                    quantity: l.qty,
                                    modifiers: l.modifiers,
                                    note: l.note,
                                })),
                                details: this.details,
                                idempotency_key: this.key,
                            }),
                        });
                        const data = await res.json().catch(() => ({}));
                        if (!res.ok || data.error) {
                            this.error = data.error || data.message || @js(__('Could not send your order. Check your connection and try again.'));
                            return;
                        }
                        try {
                            localStorage.setItem('kbi-tg-customer', JSON.stringify({
                                name: this.details.name,
                                phone: this.details.phone,
                                address: this.details.address,
                            }));
                            localStorage.removeItem(this.storageKey);
                            sessionStorage.removeItem(this.storageKey + ':key');
                            const rec = {
                                tracking_token: data.order.tracking_token,
                                display_number: data.order.display_number,
                                at: Date.now(),
                            };
                            localStorage.setItem(this.storageKey + ':last', JSON.stringify(rec));
                            this.recentOrder = rec;
                        } catch (e) {}

                        this.cart = [];
                        this.key = this.newKey();
                        this.sheet = null;
                        this.activeOrder = data.order;
                        this.view = 'order';
                        this.haptic('medium');
                        this.startPolling();
                    } catch (e) {
                        this.error = @js(__('Could not send your order. Check your connection and try again.'));
                    } finally {
                        this.sending = false;
                    }
                },

                async openOrderTracker(token) {
                    if (!token) return;
                    try {
                        const res = await fetch(`${this.statusBaseUrl}/${encodeURIComponent(token)}?lang=${encodeURIComponent(this.locale)}`, {
                            headers: { 'Accept': 'application/json' },
                        });
                        const data = await res.json().catch(() => ({}));
                        if (res.ok && data.order) {
                            this.activeOrder = data.order;
                            this.view = 'order';
                            this.startPolling();
                        }
                    } catch (e) {}
                },

                startPolling() {
                    this.stopPolling();
                    if (!this.activeOrder?.tracking_enabled || !this.activeOrder?.is_open) return;
                    this.pollTimer = setInterval(async () => {
                        if (!this.activeOrder?.tracking_token || this.view !== 'order') {
                            this.stopPolling();
                            return;
                        }
                        try {
                            const res = await fetch(`${this.statusBaseUrl}/${encodeURIComponent(this.activeOrder.tracking_token)}?lang=${encodeURIComponent(this.locale)}`, {
                                headers: { 'Accept': 'application/json' },
                            });
                            const data = await res.json().catch(() => ({}));
                            if (res.ok && data.order) {
                                this.activeOrder = data.order;
                                if (!data.order.is_open) this.stopPolling();
                            }
                        } catch (e) {}
                    }, 8000);
                },

                stopPolling() {
                    if (this.pollTimer) {
                        clearInterval(this.pollTimer);
                        this.pollTimer = null;
                    }
                },

                backToShop() {
                    this.stopPolling();
                    this.view = 'shop';
                },
            }));
        });
    </script>
</x-layouts.telegram>
