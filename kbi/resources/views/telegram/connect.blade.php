<x-layouts.telegram :title="__('KBI Owner Studio')">
    <div x-data="kbiTgConnect({
            botUsername: @js($botUsername),
            initialTab: @js($initialTab),
            initialMode: @js($initialMode),
            businessTypes: @js($businessTypes),
            locale: @js(app()->getLocale()),
            endpoints: {
                status: @js(route('telegram.api.connect.status')),
                login: @js(route('telegram.api.connect.login')),
                register: @js(route('telegram.api.connect.register')),
                createBusiness: @js(route('telegram.api.connect.businesses.create')),
                businessBase: @js(rtrim(url('/tg/api/connect/businesses'), '/')),
                disconnectAccount: @js(route('telegram.api.connect.account.disconnect')),
            },
            webUrls: {
                login: @js(route('login')),
                portal: @js(route('app.telegram')),
            },
        })" class="min-h-screen bg-mist text-ink pb-10">

        {{-- Minimal top header --}}
        <header class="bg-white border-b border-line sticky top-0 z-20">
            <div class="max-w-lg mx-auto px-4 h-13 flex items-center justify-between gap-3">
                <div class="flex items-center gap-2 min-w-0">
                    <x-logo :size="24" />
                    <span class="font-semibold text-[15px] truncate" x-text="activeBusiness ? activeBusiness.name : 'KBI'"></span>
                </div>
                <div class="flex items-center gap-2">
                    <template x-if="activeBusiness">
                        <span class="inline-flex items-center gap-1.5 text-xs font-medium px-2.5 py-1 rounded-full bg-mist">
                            <span class="h-1.5 w-1.5 rounded-full" :class="activeBusiness.mini_app.is_enabled ? 'bg-positive' : 'bg-gray'"></span>
                            <span x-text="activeBusiness.mini_app.is_enabled ? @js(__('Live')) : @js(__('Paused'))"></span>
                        </span>
                    </template>
                    <a href="{{ request()->fullUrlWithQuery(['lang' => app()->getLocale() === 'km' ? 'en' : 'km']) }}"
                       class="text-xs font-medium text-muted hover:text-ink px-2 py-1">
                        {{ app()->getLocale() === 'km' ? 'EN' : 'ខ្មែរ' }}
                    </a>
                </div>
            </div>
        </header>

        <main class="max-w-lg mx-auto px-4 pt-4 space-y-4">
            {{-- Loading --}}
            <div x-show="phase === 'loading'" class="py-16 text-center space-y-2">
                <div class="inline-flex h-8 w-8 items-center justify-center text-muted">
                    {{ icon_svg('loader-circle', 'h-5 w-5 animate-spin') }}
                </div>
                <p class="text-sm text-muted">{{ __('Loading…') }}</p>
            </div>

            {{-- Opened outside Telegram --}}
            <div x-show="phase === 'outside'" x-cloak class="bg-white rounded-2xl border border-line p-6 text-center space-y-4">
                <div class="space-y-1">
                    <h1 class="text-lg font-semibold">{{ __('Open in Telegram') }}</h1>
                    <p class="text-sm text-muted">{{ __('Open this page from KBI Official bot in Telegram.') }}</p>
                </div>
                <div class="flex flex-col gap-2">
                    <template x-if="botUsername">
                        <a :href="'https://t.me/' + botUsername" class="btn btn-primary w-full">@<span x-text="botUsername"></span></a>
                    </template>
                    <a :href="webUrls.portal" class="btn btn-secondary w-full">{{ __('Open Web Portal') }}</a>
                </div>
            </div>

            {{-- Feedback banners (color used strictly for error/confirmation) --}}
            <div x-show="error" x-cloak role="alert" class="rounded-xl bg-negative/10 text-negative px-3.5 py-2.5 text-sm" x-text="error"></div>
            <div x-show="notice" x-cloak role="status" class="rounded-xl bg-white border border-line px-3.5 py-2.5 text-sm flex items-center gap-2">
                <span class="h-2 w-2 rounded-full bg-positive shrink-0"></span>
                <span x-text="notice"></span>
            </div>

            {{-- Auth screen (Clean Register / Sign In) --}}
            <div x-show="phase === 'auth'" x-cloak>
                <section class="bg-white rounded-2xl border border-line p-5 space-y-4">
                    <div>
                        <h1 class="text-lg font-semibold">{{ __('KBI Account') }}</h1>
                        <p class="text-xs text-muted mt-0.5">{{ __('Create a shop or sign in to manage your Mini App.') }}</p>
                    </div>

                    <div class="segmented w-full" role="tablist">
                        <button type="button" class="flex-1" role="tab" :aria-selected="authTab === 'register'" @click="authTab = 'register'; error = ''">{{ __('Create account') }}</button>
                        <button type="button" class="flex-1" role="tab" :aria-selected="authTab === 'login'" @click="authTab = 'login'; error = ''">{{ __('Sign in') }}</button>
                    </div>

                    {{-- Login --}}
                    <form x-show="authTab === 'login'" x-cloak class="space-y-3" @submit.prevent="submitLogin()">
                        <label class="block">
                            <span class="label">{{ __('Email') }}</span>
                            <input type="email" x-model="loginForm.email" class="input" required autocomplete="email" placeholder="owner@shop.com">
                        </label>
                        <label class="block">
                            <span class="label">{{ __('Password') }}</span>
                            <input type="password" x-model="loginForm.password" class="input" required autocomplete="current-password">
                        </label>
                        <button type="submit" class="btn btn-primary w-full" :disabled="busy">
                            <span x-show="!busy">{{ __('Sign in') }}</span>
                            <span x-show="busy">{{ __('Connecting…') }}</span>
                        </button>
                    </form>

                    {{-- Register --}}
                    <form x-show="authTab === 'register'" class="space-y-3" @submit.prevent="submitRegister()">
                        <label class="block">
                            <span class="label">{{ __('Business name') }}</span>
                            <input type="text" x-model="registerForm.business_name" class="input" required maxlength="120" placeholder="{{ __('e.g. Angkor Coffee') }}">
                        </label>
                        <div class="grid grid-cols-2 gap-3">
                            <label class="block">
                                <span class="label">{{ __('Business type') }}</span>
                                <select x-model.number="registerForm.business_type_id" class="input" required>
                                    <template x-for="t in businessTypes" :key="t.id">
                                        <option :value="t.id" x-text="locale === 'km' ? t.name_km : t.name_en"></option>
                                    </template>
                                </select>
                            </label>
                            <label class="block">
                                <span class="label">{{ __('Currency') }}</span>
                                <select x-model="registerForm.base_currency" class="input">
                                    <option value="USD">USD ($)</option>
                                    <option value="KHR">KHR (៛)</option>
                                </select>
                            </label>
                        </div>
                        <div class="border-t border-line pt-3 space-y-3">
                            <label class="block">
                                <span class="label">{{ __('Your name') }}</span>
                                <input type="text" x-model="registerForm.name" class="input" required maxlength="120" autocomplete="name">
                            </label>
                            <label class="block">
                                <span class="label">{{ __('Email') }}</span>
                                <input type="email" x-model="registerForm.email" class="input" required maxlength="190" autocomplete="email" placeholder="owner@shop.com">
                            </label>
                            <label class="block">
                                <span class="label">{{ __('Phone (optional)') }}</span>
                                <input type="tel" x-model="registerForm.phone" class="input" maxlength="32" autocomplete="tel" placeholder="012 345 678">
                            </label>
                            <label class="block">
                                <span class="label">{{ __('Password') }}</span>
                                <input type="password" x-model="registerForm.password" class="input" required minlength="10" autocomplete="new-password">
                                <span class="hint">{{ __('Min. 10 characters with letters and numbers.') }}</span>
                            </label>
                        </div>
                        <button type="submit" class="btn btn-primary w-full" :disabled="busy">
                            <span x-show="!busy">{{ __('Create Mini App') }}</span>
                            <span x-show="busy">{{ __('Creating…') }}</span>
                        </button>
                    </form>
                </section>
            </div>

            {{-- Linked Minimalist Owner Studio --}}
            <div x-show="phase === 'builder'" x-cloak class="space-y-4">
                {{-- 3-tab navigation --}}
                <template x-if="activeBusiness">
                    <div class="segmented w-full" role="tablist">
                        <button type="button" class="flex-1" role="tab" :aria-selected="navTab === 'shop'" @click="navTab = 'shop'">{{ __('Shop') }}</button>
                        <button type="button" class="flex-1" role="tab" :aria-selected="navTab === 'products'" @click="openProductsTab()">{{ __('Products') }}</button>
                        <button type="button" class="flex-1" role="tab" :aria-selected="navTab === 'settings'" @click="navTab = 'settings'">{{ __('Settings') }}</button>
                    </div>
                </template>

                {{-- No business yet --}}
                <template x-if="!activeBusiness">
                    <section class="bg-white rounded-2xl border border-line p-5 space-y-3">
                        <h2 class="font-semibold">{{ __('Create your first shop') }}</h2>
                        <form class="space-y-3" @submit.prevent="createBusiness()">
                            <input type="text" x-model="newBizForm.name" class="input" required maxlength="120" placeholder="{{ __('Business name') }}">
                            <div class="grid grid-cols-2 gap-3">
                                <select x-model.number="newBizForm.business_type_id" class="input" required>
                                    <template x-for="t in businessTypes" :key="t.id">
                                        <option :value="t.id" x-text="locale === 'km' ? t.name_km : t.name_en"></option>
                                    </template>
                                </select>
                                <select x-model="newBizForm.base_currency" class="input">
                                    <option value="USD">USD ($)</option>
                                    <option value="KHR">KHR (៛)</option>
                                </select>
                            </div>
                            <button type="submit" class="btn btn-primary w-full" :disabled="busy">{{ __('Create Mini App') }}</button>
                        </form>
                    </section>
                </template>

                {{-- TAB 1: SHOP OVERVIEW --}}
                <template x-if="activeBusiness && navTab === 'shop'">
                    <div class="space-y-3">
                        {{-- Live toggle card --}}
                        <section class="bg-white rounded-2xl border border-line p-4 flex items-center justify-between gap-4">
                            <div>
                                <p class="font-semibold text-[15px]">{{ __('Mini App Status') }}</p>
                                <p class="text-xs text-muted" x-text="activeBusiness.mini_app.is_enabled ? @js(__('Customers can open your shop and order.')) : @js(__('Hidden from customers while paused.'))"></p>
                            </div>
                            <button type="button" @click="toggleLive()" :disabled="busy"
                                    class="btn btn-sm shrink-0"
                                    :class="activeBusiness.mini_app.is_enabled ? 'btn-secondary' : 'btn-primary'"
                                    x-text="activeBusiness.mini_app.is_enabled ? @js(__('Pause')) : @js(__('Publish'))"></button>
                        </section>

                        {{-- Customer link card --}}
                        <section class="bg-white rounded-2xl border border-line p-4 space-y-3">
                            <div class="flex items-center justify-between gap-2">
                                <p class="font-semibold text-[15px]">{{ __('Customer Shop Link') }}</p>
                                <span class="text-xs text-muted" x-text="activeBusiness.host_bot"></span>
                            </div>
                            <div class="rounded-xl bg-mist px-3 py-2.5 text-xs font-medium break-all select-all" x-text="activeBusiness.links.primary"></div>
                            <div class="grid grid-cols-2 gap-2">
                                <button type="button" class="btn btn-secondary w-full" @click="copy(activeBusiness.links.primary)">{{ __('Copy Link') }}</button>
                                <a :href="activeBusiness.links.shop_web" class="btn btn-primary w-full">{{ __('Test Shop') }}</a>
                            </div>
                        </section>

                        {{-- Clean 2-metric summary --}}
                        <section class="grid grid-cols-2 gap-3">
                            <button type="button" @click="openProductsTab()" class="bg-white rounded-2xl border border-line p-4 text-left hover:bg-white/80">
                                <p class="text-xs text-muted">{{ __('Live Products') }}</p>
                                <p class="text-2xl font-semibold tabular-nums mt-1" x-text="activeBusiness.product_count"></p>
                                <p class="text-xs text-muted mt-1">{{ __('Manage') }} →</p>
                            </button>
                            <div class="bg-white rounded-2xl border border-line p-4">
                                <p class="text-xs text-muted">{{ __('Order Receipts') }}</p>
                                <p class="text-sm font-semibold mt-2">{{ __('Sent to this chat') }}</p>
                                <p class="text-xs text-muted mt-1">{{ __('Confirm orders in 1 tap') }}</p>
                            </div>
                        </section>
                    </div>
                </template>

                {{-- TAB 2: PRODUCTS --}}
                <template x-if="activeBusiness && navTab === 'products'">
                    <div class="space-y-3">
                        <div class="flex items-center justify-between gap-2">
                            <p class="text-xs text-muted" x-text="products.length + ' ' + @js(__('items'))"></p>
                            <template x-if="activeBusiness.can_manage_products">
                                <button type="button" class="btn btn-primary btn-sm" @click="openAddProduct()">+ {{ __('Add product') }}</button>
                            </template>
                        </div>

                        <div x-show="productsLoading" class="py-10 text-center text-sm text-muted">{{ __('Loading…') }}</div>

                        <template x-if="!productsLoading && products.length === 0">
                            <div class="bg-white rounded-2xl border border-line p-8 text-center space-y-3">
                                <p class="text-sm text-muted">{{ __('No products yet.') }}</p>
                                <template x-if="activeBusiness.can_manage_products">
                                    <button type="button" class="btn btn-primary btn-sm" @click="openAddProduct()">+ {{ __('Add your first product') }}</button>
                                </template>
                            </div>
                        </template>

                        <div x-show="!productsLoading && products.length > 0" class="bg-white rounded-2xl border border-line divide-y divide-line overflow-hidden">
                            <template x-for="p in products" :key="p.id">
                                <div class="p-3.5 flex items-center gap-3">
                                    <template x-if="p.image_url">
                                        <img :src="p.image_url" alt="" class="h-12 w-12 rounded-xl object-cover bg-mist shrink-0" :class="!p.is_available && 'opacity-40 grayscale'">
                                    </template>
                                    <template x-if="!p.image_url">
                                        <div class="h-12 w-12 rounded-xl bg-mist grid place-items-center text-sm font-semibold text-muted shrink-0" x-text="(p.name_en || 'P')[0].toUpperCase()"></div>
                                    </template>
                                    <div class="flex-1 min-w-0">
                                        <div class="flex items-center gap-1.5">
                                            <p class="text-sm font-semibold truncate" :class="!p.is_available && 'text-muted line-through'" x-text="locale === 'km' && p.name_km ? p.name_km : p.name_en"></p>
                                            <template x-if="activeBusiness.is_food_or_cafe">
                                                <span class="shrink-0 rounded-full bg-mist px-1.5 py-0.5 text-[10px] font-medium text-muted" x-text="p.show_on_menu ? @js(__('Menu')) : @js(__('Product'))"></span>
                                            </template>
                                        </div>
                                        <p class="text-xs text-muted tabular-nums" x-text="p.price_formatted + (p.category_name ? ' · ' + p.category_name : '')"></p>
                                    </div>
                                    <template x-if="activeBusiness.can_manage_products">
                                        <div class="flex items-center gap-2 shrink-0">
                                            <button type="button" @click="toggleProductAvailable(p)" :disabled="busy"
                                                    class="text-xs font-medium px-2.5 py-1 rounded-full border transition-colors"
                                                    :class="p.is_available ? 'border-positive/30 text-positive bg-positive/5' : 'border-line text-muted bg-mist'"
                                                    x-text="p.is_available ? @js(__('In stock')) : @js(__('Sold out'))"></button>
                                            <button type="button" @click="openEditProduct(p)" class="btn btn-ghost btn-sm !h-8 !px-2 text-xs">{{ __('Edit') }}</button>
                                        </div>
                                    </template>
                                </div>
                            </template>
                        </div>
                    </div>
                </template>

                {{-- TAB 3: SETTINGS --}}
                <template x-if="activeBusiness && navTab === 'settings'">
                    <div class="space-y-3">
                        <form class="bg-white rounded-2xl border border-line p-4 space-y-4" @submit.prevent="saveSettings()">
                            <p class="font-semibold text-[15px]">{{ __('Order Options') }}</p>

                            <div class="grid grid-cols-3 gap-2 text-sm">
                                <label class="flex items-center gap-2 rounded-xl bg-mist px-3 py-2 cursor-pointer">
                                    <input type="checkbox" x-model="settingsForm.pickup_enabled" class="checkbox !h-4 !w-4">
                                    <span>{{ __('Pickup') }}</span>
                                </label>
                                <label class="flex items-center gap-2 rounded-xl bg-mist px-3 py-2 cursor-pointer">
                                    <input type="checkbox" x-model="settingsForm.delivery_enabled" class="checkbox !h-4 !w-4">
                                    <span>{{ __('Delivery') }}</span>
                                </label>
                                <label class="flex items-center gap-2 rounded-xl bg-mist px-3 py-2 cursor-pointer">
                                    <input type="checkbox" x-model="settingsForm.takeaway_enabled" class="checkbox !h-4 !w-4">
                                    <span>{{ __('Takeaway') }}</span>
                                </label>
                            </div>

                            <template x-if="activeBusiness.is_food_or_cafe">
                                <div class="flex items-center justify-between gap-4 pt-1 border-t border-line">
                                    <span>
                                        <span class="block text-sm font-medium">{{ __('Digital menu + products combined') }}</span>
                                        <span class="block text-xs text-muted">{{ __('Restaurants & cafés automatically show both menu items and shop products.') }}</span>
                                    </span>
                                    <span class="badge badge-positive shrink-0">{{ __('Auto') }}</span>
                                </div>
                            </template>
                            <template x-if="!activeBusiness.is_food_or_cafe">
                                <label class="flex items-center justify-between gap-4 pt-1 border-t border-line cursor-pointer">
                                    <span>
                                        <span class="block text-sm font-medium">{{ __('Show all products') }}</span>
                                        <span class="block text-xs text-muted">{{ __('Off = only items marked “On menu”.') }}</span>
                                    </span>
                                    <input type="checkbox" x-model="settingsForm.show_all_products" class="checkbox">
                                </label>
                            </template>

                            <div class="grid grid-cols-2 gap-3 pt-1 border-t border-line">
                                <label class="block">
                                    <span class="label">{{ __('Button (EN)') }}</span>
                                    <input type="text" x-model="settingsForm.button_text_en" class="input" maxlength="64" placeholder="Open Shop">
                                </label>
                                <label class="block">
                                    <span class="label">{{ __('Button (KM)') }}</span>
                                    <input type="text" x-model="settingsForm.button_text_km" class="input" maxlength="64" lang="km" placeholder="បើកហាង">
                                </label>
                            </div>

                            <label class="block">
                                <span class="label">{{ __('Short greeting (optional)') }}</span>
                                <input type="text" x-model="settingsForm.welcome_message_en" class="input" maxlength="300" placeholder="{{ __('e.g. Fresh coffee daily 7am–8pm') }}">
                            </label>

                            <button type="submit" class="btn btn-primary w-full" :disabled="busy">
                                <span x-show="!busy">{{ __('Save Settings') }}</span>
                                <span x-show="busy">{{ __('Saving…') }}</span>
                            </button>
                        </form>

                        {{-- Optional Own Bot --}}
                        <section class="bg-white rounded-2xl border border-line p-4 space-y-3">
                            <div class="flex items-center justify-between gap-2">
                                <div>
                                    <p class="font-semibold text-[15px]">{{ __('Own Bot (Optional)') }}</p>
                                    <p class="text-xs text-muted">{{ __('Use your own @BotFather bot instead of the default KBI shop bot.') }}</p>
                                </div>
                                <span class="text-xs text-muted" x-text="activeBusiness.mini_app.has_custom_bot ? ('@' + activeBusiness.mini_app.custom_bot_username) : @js(__('Default'))"></span>
                            </div>

                            <template x-if="activeBusiness.mini_app.has_custom_bot">
                                <div class="grid grid-cols-2 gap-2">
                                    <button type="button" class="btn btn-secondary w-full" @click="syncCustomBot()" :disabled="busy">{{ __('Re-sync') }}</button>
                                    <button type="button" class="btn btn-ghost text-negative w-full" @click="disconnectCustomBot()" :disabled="busy">{{ __('Disconnect') }}</button>
                                </div>
                            </template>

                            <template x-if="!activeBusiness.mini_app.has_custom_bot">
                                <form class="flex gap-2" @submit.prevent="connectCustomBot()">
                                    <input type="password" x-model="botToken" class="input flex-1" autocomplete="off" required placeholder="{{ __('Paste @BotFather token') }}">
                                    <button type="submit" class="btn btn-secondary shrink-0" :disabled="busy || !botToken.trim()">{{ __('Connect') }}</button>
                                </form>
                            </template>
                        </section>

                        {{-- Business & Account footer --}}
                        <section class="bg-white rounded-2xl border border-line p-4 space-y-3">
                            <div class="flex items-center justify-between gap-2">
                                <div class="min-w-0">
                                    <p class="text-sm font-medium truncate" x-text="user?.name"></p>
                                    <p class="text-xs text-muted truncate" x-text="user?.email"></p>
                                </div>
                                <button type="button" class="text-xs font-medium text-negative px-2 py-1" @click="disconnectAccount()" :disabled="busy">{{ __('Disconnect') }}</button>
                            </div>

                            <template x-if="businesses.length > 1">
                                <select class="input" :value="activeBusinessId" @change="selectBusiness($event.target.value)">
                                    <template x-for="b in businesses" :key="b.id">
                                        <option :value="b.id" x-text="b.name"></option>
                                    </template>
                                </select>
                            </template>

                            <div class="flex items-center justify-between pt-1 border-t border-line text-xs">
                                <button type="button" class="font-medium underline underline-offset-4" @click="showNewBiz = !showNewBiz">
                                    <span x-show="!showNewBiz">+ {{ __('Add another shop') }}</span>
                                    <span x-show="showNewBiz">{{ __('Cancel') }}</span>
                                </button>
                                <a :href="activeBusiness.links.portal_dashboard" target="_blank" rel="noopener" class="text-muted hover:text-ink">{{ __('Full KBI Portal') }} →</a>
                            </div>

                            <form x-show="showNewBiz" x-cloak class="space-y-2.5 pt-2" @submit.prevent="createBusiness()">
                                <input type="text" x-model="newBizForm.name" class="input" required maxlength="120" placeholder="{{ __('New business name') }}">
                                <div class="grid grid-cols-2 gap-2">
                                    <select x-model.number="newBizForm.business_type_id" class="input" required>
                                        <template x-for="t in businessTypes" :key="t.id">
                                            <option :value="t.id" x-text="locale === 'km' ? t.name_km : t.name_en"></option>
                                        </template>
                                    </select>
                                    <select x-model="newBizForm.base_currency" class="input">
                                        <option value="USD">USD ($)</option>
                                        <option value="KHR">KHR (៛)</option>
                                    </select>
                                </div>
                                <button type="submit" class="btn btn-primary btn-sm w-full" :disabled="busy">{{ __('Create Shop') }}</button>
                            </form>
                        </section>
                    </div>
                </template>
            </div>
        </main>

        {{-- Minimal Product Add / Edit Sheet --}}
        <div x-show="productModal" x-cloak class="fixed inset-0 z-40" @keydown.escape.window="productModal = null">
            <div class="absolute inset-0 bg-ink/30" @click="productModal = null"></div>
            <div class="absolute inset-x-0 bottom-0 bg-white rounded-t-2xl p-5 max-w-lg mx-auto space-y-4 pb-[max(1.25rem,env(safe-area-inset-bottom))]">
                <div class="flex items-center justify-between">
                    <h2 class="font-semibold text-base" x-text="productModal === 'add' ? @js(__('Add product')) : @js(__('Edit product'))"></h2>
                    <button type="button" class="btn btn-ghost btn-icon btn-sm" @click="productModal = null">{{ icon_svg('x', 'h-4 w-4') }}</button>
                </div>
                <form class="space-y-3" @submit.prevent="saveProduct()">
                    <label class="block">
                        <span class="label">{{ __('Product name') }}</span>
                        <input type="text" x-model="productForm.name_en" class="input" required maxlength="120" placeholder="{{ __('e.g. Iced Latte') }}">
                    </label>
                    <label class="block">
                        <span class="label">{{ __('Khmer name (optional)') }}</span>
                        <input type="text" x-model="productForm.name_km" class="input" maxlength="120" lang="km">
                    </label>
                    <div class="grid grid-cols-2 gap-3">
                        <label class="block">
                            <span class="label">{{ __('Price') }} (<span x-text="activeBusiness?.base_currency || 'USD'"></span>)</span>
                            <input type="text" x-model="productForm.price" class="input tabular-nums" inputmode="decimal" required placeholder="2.50">
                        </label>
                        <template x-if="productModal === 'add' && categories.length > 0">
                            <label class="block">
                                <span class="label">{{ __('Category') }}</span>
                                <select x-model="productForm.product_category_id" class="input">
                                    <option value="">{{ __('None') }}</option>
                                    <template x-for="c in categories" :key="c.id">
                                        <option :value="c.id" x-text="locale === 'km' && c.name_km ? c.name_km : c.name_en"></option>
                                    </template>
                                </select>
                            </label>
                        </template>
                    </div>
                    <label class="flex items-center justify-between py-1 cursor-pointer">
                        <span class="text-sm" x-text="activeBusiness?.is_food_or_cafe ? @js(__('Include in QR Digital Menu')) : @js(__('Visible on Mini App'))"></span>
                        <input type="checkbox" x-model="productForm.show_on_menu" class="checkbox">
                    </label>
                    <button type="submit" class="btn btn-primary w-full" :disabled="busy">
                        <span x-show="!busy">{{ __('Save') }}</span>
                        <span x-show="busy">{{ __('Saving…') }}</span>
                    </button>
                </form>
            </div>
        </div>
    </div>

    <script>
        document.addEventListener('alpine:init', () => {
            Alpine.data('kbiTgConnect', (cfg) => ({
                ...cfg,
                phase: 'loading',
                authTab: cfg.initialMode || 'register',
                navTab: 'shop',
                initData: '',
                busy: false,
                error: '',
                notice: '',
                user: null,
                businesses: [],
                activeBusinessId: null,
                showNewBiz: false,
                botToken: '',
                products: [],
                categories: [],
                productsLoading: false,
                productModal: null,
                productForm: { id: null, name_en: '', name_km: '', price: '', product_category_id: '', show_on_menu: true, is_available: true },
                loginForm: { email: '', password: '' },
                registerForm: {
                    name: '', email: '', phone: '', password: '',
                    business_name: '', business_type_id: cfg.businessTypes[0]?.id ?? null, base_currency: 'USD',
                },
                newBizForm: {
                    name: '', business_type_id: cfg.businessTypes[0]?.id ?? null, base_currency: 'USD',
                },
                settingsForm: {
                    is_enabled: true, show_all_products: false, pickup_enabled: true, delivery_enabled: false,
                    takeaway_enabled: true, button_text_en: 'Open Shop', button_text_km: 'បើកហាង',
                    welcome_message_en: '', welcome_message_km: '',
                },

                get activeBusiness() {
                    return this.businesses.find((b) => b.id === Number(this.activeBusinessId)) || this.businesses[0] || null;
                },

                async init() {
                    const tg = window.Telegram && window.Telegram.WebApp;
                    this.initData = (tg && tg.initData) || '';
                    if (!this.initData) {
                        this.phase = 'outside';
                        return;
                    }
                    const tgUser = tg?.initDataUnsafe?.user;
                    if (tgUser) {
                        const fullName = [tgUser.first_name, tgUser.last_name].filter(Boolean).join(' ').trim();
                        if (fullName) this.registerForm.name = fullName;
                    }
                    if (this.initialTab === 'new-business') {
                        this.navTab = 'settings';
                        this.showNewBiz = true;
                    }
                    await this.loadStatus();
                },

                async api(url, method = 'POST', body = {}) {
                    this.error = '';
                    this.notice = '';
                    const res = await fetch(url, {
                        method,
                        headers: {
                            'Content-Type': 'application/json',
                            'Accept': 'application/json',
                            'X-Telegram-Init-Data': this.initData,
                        },
                        body: method === 'GET' ? undefined : JSON.stringify(body),
                    });
                    const data = await res.json().catch(() => ({}));
                    if (!res.ok) {
                        const firstErr = data?.errors ? Object.values(data.errors).flat()[0] : null;
                        throw new Error(firstErr || data?.message || @js(__('Something went wrong. Please try again.')));
                    }
                    return data;
                },

                applyState(data) {
                    if (!data.linked) {
                        this.user = null;
                        this.businesses = [];
                        this.activeBusinessId = null;
                        this.phase = 'auth';
                        return;
                    }
                    this.user = data.user;
                    this.businesses = data.businesses || [];
                    this.activeBusinessId = data.active_business_id || this.businesses[0]?.id || null;
                    this.syncSettingsForm();
                    this.phase = 'builder';
                },

                syncSettingsForm() {
                    const b = this.activeBusiness;
                    if (!b) return;
                    const m = b.mini_app;
                    this.settingsForm = {
                        is_enabled: !!m.is_enabled,
                        show_all_products: !!m.show_all_products,
                        pickup_enabled: !!m.pickup_enabled,
                        delivery_enabled: !!m.delivery_enabled,
                        takeaway_enabled: !!m.takeaway_enabled,
                        button_text_en: m.button_text_en || 'Open Shop',
                        button_text_km: m.button_text_km || 'បើកហាង',
                        welcome_message_en: m.welcome_message_en || '',
                        welcome_message_km: m.welcome_message_km || '',
                    };
                },

                async loadStatus() {
                    this.phase = 'loading';
                    try {
                        const data = await this.api(this.endpoints.status, 'POST', {});
                        this.applyState(data);
                    } catch (e) {
                        this.error = e.message;
                        this.phase = 'outside';
                    }
                },

                async openProductsTab() {
                    this.navTab = 'products';
                    const b = this.activeBusiness;
                    if (!b) return;
                    this.productsLoading = true;
                    try {
                        const data = await this.api(`${this.endpoints.businessBase}/${encodeURIComponent(b.slug)}/products`, 'POST', {});
                        this.products = data.products || [];
                        this.categories = data.categories || [];
                    } catch (e) {
                        this.error = e.message;
                    } finally {
                        this.productsLoading = false;
                    }
                },

                openAddProduct() {
                    this.productForm = { id: null, name_en: '', name_km: '', price: '', product_category_id: '', show_on_menu: true, is_available: true };
                    this.productModal = 'add';
                },

                openEditProduct(p) {
                    this.productForm = {
                        id: p.id, name_en: p.name_en, name_km: p.name_km || '', price: p.price_decimal,
                        product_category_id: '', show_on_menu: !!p.show_on_menu, is_available: !!p.is_available,
                    };
                    this.productModal = 'edit';
                },

                async saveProduct() {
                    const b = this.activeBusiness;
                    if (!b) return;
                    this.busy = true;
                    try {
                        const isAdd = this.productModal === 'add';
                        const url = isAdd
                            ? `${this.endpoints.businessBase}/${encodeURIComponent(b.slug)}/products/create`
                            : `${this.endpoints.businessBase}/${encodeURIComponent(b.slug)}/products/${this.productForm.id}`;
                        const payload = {
                            name_en: this.productForm.name_en,
                            name_km: this.productForm.name_km,
                            price: this.productForm.price,
                            show_on_menu: !!this.productForm.show_on_menu,
                            is_available: !!this.productForm.is_available,
                        };
                        if (isAdd && this.productForm.product_category_id) {
                            payload.product_category_id = Number(this.productForm.product_category_id);
                        }
                        const data = await this.api(url, isAdd ? 'POST' : 'PATCH', payload);
                        this.products = data.products || [];
                        if (typeof data.product_count === 'number') b.product_count = data.product_count;
                        this.productModal = null;
                        this.notice = isAdd ? @js(__('Product added.')) : @js(__('Product updated.'));
                    } catch (e) {
                        this.error = e.message;
                    } finally {
                        this.busy = false;
                    }
                },

                async toggleProductAvailable(p) {
                    const b = this.activeBusiness;
                    if (!b) return;
                    this.busy = true;
                    try {
                        const data = await this.api(`${this.endpoints.businessBase}/${encodeURIComponent(b.slug)}/products/${p.id}`, 'PATCH', {
                            is_available: !p.is_available,
                        });
                        this.products = data.products || [];
                        if (typeof data.product_count === 'number') b.product_count = data.product_count;
                    } catch (e) {
                        this.error = e.message;
                    } finally {
                        this.busy = false;
                    }
                },

                async toggleLive() {
                    this.settingsForm.is_enabled = !this.activeBusiness.mini_app.is_enabled;
                    await this.saveSettings();
                },

                async submitLogin() {
                    this.busy = true;
                    try {
                        const data = await this.api(this.endpoints.login, 'POST', this.loginForm);
                        this.loginForm.password = '';
                        this.applyState(data);
                        this.notice = @js(__('Connected.'));
                    } catch (e) {
                        this.error = e.message;
                    } finally {
                        this.busy = false;
                    }
                },

                async submitRegister() {
                    this.busy = true;
                    try {
                        const data = await this.api(this.endpoints.register, 'POST', this.registerForm);
                        this.registerForm.password = '';
                        this.applyState(data);
                        this.notice = @js(__('Your Mini App is live.'));
                    } catch (e) {
                        this.error = e.message;
                    } finally {
                        this.busy = false;
                    }
                },

                async createBusiness() {
                    this.busy = true;
                    try {
                        const data = await this.api(this.endpoints.createBusiness, 'POST', this.newBizForm);
                        this.newBizForm.name = '';
                        this.showNewBiz = false;
                        this.navTab = 'shop';
                        this.applyState(data);
                        this.notice = @js(__('Shop created.'));
                    } catch (e) {
                        this.error = e.message;
                    } finally {
                        this.busy = false;
                    }
                },

                async selectBusiness(id) {
                    const target = this.businesses.find((b) => b.id === Number(id));
                    if (!target) return;
                    this.busy = true;
                    try {
                        const data = await this.api(`${this.endpoints.businessBase}/${encodeURIComponent(target.slug)}/select`, 'POST', {});
                        this.applyState(data);
                    } catch (e) {
                        this.error = e.message;
                    } finally {
                        this.busy = false;
                    }
                },

                async saveSettings() {
                    const b = this.activeBusiness;
                    if (!b) return;
                    this.busy = true;
                    try {
                        const data = await this.api(`${this.endpoints.businessBase}/${encodeURIComponent(b.slug)}/settings`, 'POST', this.settingsForm);
                        this.applyState(data);
                        this.notice = @js(__('Saved.'));
                    } catch (e) {
                        this.error = e.message;
                    } finally {
                        this.busy = false;
                    }
                },

                async connectCustomBot() {
                    const b = this.activeBusiness;
                    if (!b || !this.botToken.trim()) return;
                    this.busy = true;
                    try {
                        const data = await this.api(`${this.endpoints.businessBase}/${encodeURIComponent(b.slug)}/custom-bot`, 'POST', {
                            custom_bot_token: this.botToken.trim(),
                        });
                        this.botToken = '';
                        this.applyState(data);
                        this.notice = data.warning || @js(__('Bot connected.'));
                    } catch (e) {
                        this.error = e.message;
                    } finally {
                        this.busy = false;
                    }
                },

                async syncCustomBot() {
                    const b = this.activeBusiness;
                    if (!b) return;
                    this.busy = true;
                    try {
                        const data = await this.api(`${this.endpoints.businessBase}/${encodeURIComponent(b.slug)}/custom-bot/sync`, 'POST', {});
                        this.applyState(data);
                        this.notice = data.warning || @js(__('Bot synced.'));
                    } catch (e) {
                        this.error = e.message;
                    } finally {
                        this.busy = false;
                    }
                },

                async disconnectCustomBot() {
                    const b = this.activeBusiness;
                    if (!b) return;
                    this.busy = true;
                    try {
                        const data = await this.api(`${this.endpoints.businessBase}/${encodeURIComponent(b.slug)}/custom-bot`, 'DELETE', {});
                        this.applyState(data);
                        this.notice = @js(__('Bot disconnected.'));
                    } catch (e) {
                        this.error = e.message;
                    } finally {
                        this.busy = false;
                    }
                },

                async disconnectAccount() {
                    this.busy = true;
                    try {
                        const data = await this.api(this.endpoints.disconnectAccount, 'DELETE', {});
                        this.applyState(data);
                    } catch (e) {
                        this.error = e.message;
                    } finally {
                        this.busy = false;
                    }
                },

                async copy(text) {
                    try {
                        await navigator.clipboard.writeText(text);
                        this.notice = @js(__('Link copied.'));
                    } catch (e) {
                        this.error = @js(__('Could not copy link.'));
                    }
                },
            }));
        });
    </script>
</x-layouts.telegram>
