<div>
    <x-page-header :title="__('Telegram Mini App')" :subtitle="__('Let customers browse your products and place orders directly inside Telegram.')">
        <x-slot:actions>
            <span class="badge {{ $miniApp->is_enabled ? 'badge-positive' : '' }}">
                <span class="dot {{ $miniApp->is_enabled ? 'bg-positive' : 'bg-gray' }}"></span>
                {{ $miniApp->is_enabled ? __('Live') : __('Not published') }}
            </span>
            <a href="{{ $shopWebUrl }}" target="_blank" rel="noopener" class="btn btn-secondary">
                {{ icon_svg('eye', 'h-4 w-4') }} {{ __('Preview') }}
            </a>
        </x-slot:actions>
    </x-page-header>

    <div class="grid lg:grid-cols-[1.2fr_1fr] gap-5 items-start">
        <div class="space-y-5">
            {{-- Step 1: Connect KBI Main Bot --}}
            <section class="card card-pad space-y-4">
                <div class="flex items-start justify-between gap-3">
                    <div>
                        <h2 class="section-title">{{ __('Connect with KBI Telegram Bot') }}</h2>
                        <p class="text-[13px] text-muted mt-0.5">
                            @if ($botUsername)
                                {{ __('Search @:bot in Telegram or tap below to link your KBI account in one step.', ['bot' => $botUsername]) }}
                            @else
                                {{ __('Link your Telegram account to manage your Mini App directly from Telegram.') }}
                            @endif
                        </p>
                    </div>
                    <span class="badge {{ $account ? 'badge-positive' : '' }}">
                        {{ $account ? __('Connected') : __('Not connected') }}
                    </span>
                </div>

                @if ($account)
                    <div class="rounded-[var(--radius-md)] bg-mist p-4 flex flex-wrap items-center justify-between gap-3">
                        <div class="min-w-0">
                            <p class="font-medium">{{ $account->displayHandle() }}</p>
                            <p class="text-[13px] text-muted">{{ __('Connected :d', ['d' => local_time($account->linked_at)]) }}</p>
                        </div>
                        <div class="flex items-center gap-2">
                            @if ($botUsername)
                                <a href="https://t.me/{{ $botUsername }}" target="_blank" rel="noopener" class="btn btn-secondary btn-sm">
                                    {{ icon_svg('send', 'h-4 w-4') }} {{ __('Open bot') }}
                                </a>
                            @endif
                            <button type="button" wire:click="disconnectTelegramAccount" wire:confirm="{{ __('Disconnect your Telegram account from KBI?') }}" class="btn btn-ghost btn-sm text-negative">
                                {{ __('Disconnect') }}
                            </button>
                        </div>
                    </div>
                @else
                    <div class="space-y-3">
                        <button type="button" wire:click="generateConnectLink" class="btn btn-primary" @disabled(! $botUsername)>
                            {{ icon_svg('send', 'h-4 w-4') }} {{ __('Connect via Telegram') }}
                        </button>
                        @if (! $botUsername)
                            <p class="hint">{{ __('The platform administrator has not configured TELEGRAM_BOT_USERNAME yet.') }}</p>
                        @endif
                        @if ($connectLink)
                            <div class="rounded-[var(--radius-md)] bg-mist p-4 flex flex-col sm:flex-row gap-4 items-center">
                                @if ($connectQr)
                                    <div class="w-28 shrink-0 rounded-lg bg-white p-1.5 ring-1 ring-line [&_svg]:w-full [&_svg]:h-auto" role="img" aria-label="{{ __('QR code to connect Telegram') }}">{!! $connectQr !!}</div>
                                @endif
                                <div class="space-y-2 min-w-0 text-sm">
                                    <p class="font-medium">{{ __('Open Telegram and press Start to finish linking:') }}</p>
                                    <a href="{{ $connectLink }}" target="_blank" rel="noopener" class="btn btn-primary btn-sm">
                                        {{ __('Open in Telegram') }} →
                                    </a>
                                    <p class="text-xs text-muted">{{ __('Link expires :d', ['d' => $connectLinkExpiresAt]) }}</p>
                                </div>
                            </div>
                        @endif
                    </div>
                @endif
            </section>

            {{-- Step 2: Storefront & Ordering Settings --}}
            <form wire:submit="saveSettings" class="card card-pad space-y-5">
                <div class="flex items-center justify-between gap-3">
                    <h2 class="section-title">{{ __('Mini App storefront') }}</h2>
                    <span class="text-[13px] text-muted">{{ trans_choice(':n product live|:n products live', $productCount, ['n' => $productCount]) }}</span>
                </div>

                @if ($productCount === 0)
                    <div class="rounded-[var(--radius-md)] bg-mist px-4 py-3 flex flex-wrap items-center justify-between gap-2 text-sm">
                        <span class="text-muted">{{ __('No products are currently visible in your Mini App.') }}</span>
                        <a href="{{ route('app.products.create') }}" wire:navigate class="font-semibold underline underline-offset-4">{{ __('Add product') }}</a>
                    </div>
                @endif

                <div class="divide-hair">
                    <label class="flex items-center justify-between gap-4 py-3 cursor-pointer">
                        <span>
                            <span class="block text-[15px] font-medium">{{ __('Publish Telegram Mini App') }}</span>
                            <span class="block text-[13px] text-muted">{{ $allowed ? __('Customers can open your shop and order inside Telegram.') : __('Not included in your plan.') }}</span>
                        </span>
                        <input type="checkbox" wire:model="form.is_enabled" class="checkbox" @disabled(! $allowed)>
                    </label>

                    @if ($isFoodOrCafe)
                        <div class="flex items-center justify-between gap-4 py-3">
                            <span>
                                <span class="block text-[15px] font-medium">{{ __('Digital menu + products combined') }}</span>
                                <span class="block text-[13px] text-muted">{{ __('Restaurants & cafés automatically show both menu items and shop products.') }}</span>
                            </span>
                            <span class="badge badge-positive shrink-0">{{ __('Auto') }}</span>
                        </div>
                    @else
                        <label class="flex items-center justify-between gap-4 py-3 cursor-pointer">
                            <span>
                                <span class="block text-[15px] font-medium">{{ __('Show all active products') }}</span>
                                <span class="block text-[13px] text-muted">{{ __('When off, only products marked “On menu” appear in Telegram.') }}</span>
                            </span>
                            <input type="checkbox" wire:model="form.show_all_products" class="checkbox">
                        </label>
                    @endif

                    <label class="flex items-center justify-between gap-4 py-3 cursor-pointer">
                        <span>
                            <span class="block text-[15px] font-medium">{{ __('Pickup') }}</span>
                            <span class="block text-[13px] text-muted">{{ __('Customers collect their order at your shop.') }}</span>
                        </span>
                        <input type="checkbox" wire:model="form.pickup_enabled" class="checkbox">
                    </label>

                    <label class="flex items-center justify-between gap-4 py-3 cursor-pointer">
                        <span>
                            <span class="block text-[15px] font-medium">{{ __('Delivery') }}</span>
                            <span class="block text-[13px] text-muted">{{ __('Ask customers for a delivery address at checkout.') }}</span>
                        </span>
                        <input type="checkbox" wire:model="form.delivery_enabled" class="checkbox">
                    </label>

                    <label class="flex items-center justify-between gap-4 py-3 cursor-pointer">
                        <span>
                            <span class="block text-[15px] font-medium">{{ __('Takeaway') }}</span>
                            <span class="block text-[13px] text-muted">{{ __('Quick takeaway ordering.') }}</span>
                        </span>
                        <input type="checkbox" wire:model="form.takeaway_enabled" class="checkbox">
                    </label>
                </div>

                <div class="grid sm:grid-cols-2 gap-4">
                    <x-field :label="__('Button label (English)')" for="tg-be" error="form.button_text_en">
                        <input id="tg-be" wire:model="form.button_text_en" class="input" maxlength="64" placeholder="Open Shop">
                    </x-field>
                    <x-field :label="__('Button label (Khmer)')" for="tg-bk" error="form.button_text_km">
                        <input id="tg-bk" wire:model="form.button_text_km" class="input" maxlength="64" lang="km" placeholder="បើកហាង">
                    </x-field>
                </div>

                <div class="grid sm:grid-cols-2 gap-4">
                    <x-field :label="__('Welcome message (English)')" for="tg-we" error="form.welcome_message_en">
                        <textarea id="tg-we" wire:model="form.welcome_message_en" class="input" rows="2" maxlength="600"></textarea>
                    </x-field>
                    <x-field :label="__('Welcome message (Khmer)')" for="tg-wk" error="form.welcome_message_km">
                        <textarea id="tg-wk" wire:model="form.welcome_message_km" class="input" rows="2" maxlength="600" lang="km"></textarea>
                    </x-field>
                </div>

                @error('form.is_enabled')<p class="error">{{ $message }}</p>@enderror

                <div class="flex justify-end">
                    <button class="btn btn-primary" wire:loading.attr="disabled">{{ __('Save') }}</button>
                </div>
            </form>
        </div>

        <div class="space-y-5">
            {{-- Share Links & QR Code --}}
            <section class="card card-pad space-y-4">
                <h2 class="section-title">{{ __('Share your Mini App') }}</h2>
                <div class="flex flex-col sm:flex-row gap-5 items-start" x-data="{ copied: '' }">
                    <div class="w-36 shrink-0 rounded-[var(--radius-md)] bg-white ring-1 ring-line p-2 [&_svg]:w-full [&_svg]:h-auto" role="img" aria-label="{{ __('QR code for your Telegram Mini App') }}">{!! $qr !!}</div>
                    <div class="space-y-3.5 min-w-0 flex-1 text-[14px]">
                        @if ($customBotUrl)
                            <div>
                                <p class="text-xs text-muted">{{ __('Your own Telegram bot') }}</p>
                                <p class="font-medium break-all">{{ $customBotUrl }}</p>
                                <button type="button" class="text-xs underline underline-offset-4" @click="navigator.clipboard.writeText(@js($customBotUrl)); copied = 'c'" x-text="copied === 'c' ? @js(__('Copied')) : @js(__('Copy link'))"></button>
                            </div>
                        @endif
                        @if ($directMiniAppUrl)
                            <div>
                                <p class="text-xs text-muted">{{ __('Direct Telegram Mini App link') }}</p>
                                <p class="font-medium break-all">{{ $directMiniAppUrl }}</p>
                                <button type="button" class="text-xs underline underline-offset-4" @click="navigator.clipboard.writeText(@js($directMiniAppUrl)); copied = 'd'" x-text="copied === 'd' ? @js(__('Copied')) : @js(__('Copy link'))"></button>
                            </div>
                        @endif
                        @if ($sharedBotUrl)
                            <div>
                                <p class="text-xs text-muted">{{ __('Customer Display Bot shop link') }}</p>
                                <p class="font-medium break-all">{{ $sharedBotUrl }}</p>
                                <button type="button" class="text-xs underline underline-offset-4" @click="navigator.clipboard.writeText(@js($sharedBotUrl)); copied = 's'" x-text="copied === 's' ? @js(__('Copied')) : @js(__('Copy link'))"></button>
                            </div>
                        @endif
                        <div>
                            <p class="text-xs text-muted">{{ __('Mini App URL') }}</p>
                            <p class="font-medium break-all">{{ $shopWebUrl }}</p>
                            <button type="button" class="text-xs underline underline-offset-4" @click="navigator.clipboard.writeText(@js($shopWebUrl)); copied = 'w'" x-text="copied === 'w' ? @js(__('Copied')) : @js(__('Copy link'))"></button>
                        </div>
                    </div>
                </div>
            </section>

            {{-- Step 3: Optional Own White-Label Bot (@BotFather) --}}
            <section class="card card-pad space-y-4">
                <div class="flex items-start justify-between gap-3">
                    <div>
                        <h2 class="section-title">{{ __('Use your own bot (optional)') }}</h2>
                        <p class="text-[13px] text-muted mt-0.5">{{ __('Connect a bot token from @BotFather so customers buy under your own @bot name.') }}</p>
                    </div>
                    <span class="badge {{ $miniApp->hasCustomBot() ? 'badge-positive' : '' }}">
                        {{ $miniApp->hasCustomBot() ? '@'.$miniApp->custom_bot_username : __('KBI Main Bot') }}
                    </span>
                </div>

                @if ($miniApp->hasCustomBot())
                    <div class="rounded-[var(--radius-md)] bg-mist p-4 space-y-2 text-sm">
                        <div class="flex items-center justify-between gap-2">
                            <span class="font-semibold">{{ $miniApp->custom_bot_name }}</span>
                            <span class="text-xs text-muted">@{{ $miniApp->custom_bot_username }}</span>
                        </div>
                        <p class="text-xs text-muted">
                            @if ($miniApp->webhook_registered_at)
                                {{ __('Webhook & menu button synced :d', ['d' => local_time($miniApp->webhook_registered_at)]) }}
                            @else
                                {{ __('Webhook not synced yet. Click Re-sync once your site runs on HTTPS.') }}
                            @endif
                        </p>
                    </div>
                    <div class="flex flex-wrap gap-2">
                        <button type="button" wire:click="syncCustomBot" class="btn btn-secondary btn-sm">{{ icon_svg('refresh-cw', 'h-4 w-4') }} {{ __('Re-sync bot') }}</button>
                        <button type="button" wire:click="disconnectCustomBot" wire:confirm="{{ __('Disconnect your own bot? Your Mini App will continue working through the KBI Main Bot.') }}" class="btn btn-ghost btn-sm text-negative">{{ __('Disconnect own bot') }}</button>
                    </div>
                @else
                    <form wire:submit="connectCustomBot" class="space-y-3">
                        <ol class="text-[13px] text-muted list-decimal list-inside space-y-1">
                            <li>{{ __('Open @BotFather in Telegram and send /newbot.') }}</li>
                            <li>{{ __('Choose a display name and a username ending in “bot”.') }}</li>
                            <li>{{ __('Paste the HTTP API token below — KBI configures its webhook and Menu Button automatically.') }}</li>
                        </ol>
                        <x-field :label="__('Bot token from @BotFather')" for="tg-cbt" error="customBotToken">
                            <input id="tg-cbt" type="password" wire:model="customBotToken" class="input" autocomplete="off" placeholder="123456789:ABCdef...">
                        </x-field>
                        <button class="btn btn-secondary w-full" wire:loading.attr="disabled" @disabled(! $allowed)>
                            {{ __('Connect own bot') }}
                        </button>
                    </form>
                @endif
            </section>
        </div>
    </div>
</div>
