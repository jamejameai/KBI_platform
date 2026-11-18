<div>
    <x-page-header :title="__('Settings')" />
    <div class="grid lg:grid-cols-[200px_1fr] gap-6 items-start">
        <nav class="flex lg:flex-col gap-1 overflow-x-auto" aria-label="{{ __('Settings sections') }}">
            @foreach (['profile' => __('Business profile'), 'operations' => __('Sales & stock'), 'rate' => __('Exchange rate'), 'payments' => __('Payments'),
                'notifications' => __('Notifications'), 'branches' => __('Branches'), 'plan' => __('Plan'), 'support' => __('Support access')] as $k => $label)
                <button type="button" wire:click="$set('tab', '{{ $k }}')" class="nav-item whitespace-nowrap" @if ($tab === $k) aria-current="page" @endif>{{ $label }}</button>
            @endforeach
        </nav>

        <div class="min-w-0 max-w-3xl">
        @if ($tab === 'profile')
            <form wire:submit="saveProfile" class="space-y-4">
                <section class="card card-pad space-y-4">
                    <div class="grid sm:grid-cols-2 gap-4">
                        <x-field :label="__('Business name')" for="pn" error="profile.name"><input id="pn" wire:model="profile.name" class="input"></x-field>
                        <x-field :label="__('Khmer name')" for="pk" error="profile.name_km"><input id="pk" wire:model="profile.name_km" class="input" lang="km"></x-field>
                    </div>
                    <x-field :label="__('Type of business')" for="pt" error="profile.business_type_id" :hint="__('Changes which modules are shown (tables, kitchen, appointments…).')">
                        <select id="pt" wire:model="profile.business_type_id" class="input">@foreach ($types as $t)<option value="{{ $t->id }}">{{ loc($t) }}</option>@endforeach</select>
                    </x-field>
                    <div class="grid sm:grid-cols-2 gap-4">
                        <x-field :label="__('Description (English)')" for="pde"><textarea id="pde" wire:model="profile.description" class="input" rows="3"></textarea></x-field>
                        <x-field :label="__('Description (Khmer)')" for="pdk"><textarea id="pdk" wire:model="profile.description_km" class="input" rows="3" lang="km"></textarea></x-field>
                    </div>
                    <div class="grid sm:grid-cols-2 gap-4">
                        <x-field :label="__('Phone')" for="pp" error="profile.phone"><input id="pp" wire:model="profile.phone" class="input" type="tel"></x-field>
                        <x-field :label="__('Email')" for="pe" error="profile.email"><input id="pe" wire:model="profile.email" class="input" type="email"></x-field>
                    </div>
                    <x-field :label="__('Address')" for="pa"><input id="pa" wire:model="profile.address" class="input"></x-field>
                    <x-field :label="__('Menu language shown first')" for="pl"><select id="pl" wire:model="profile.default_locale" class="input"><option value="km">ខ្មែរ</option><option value="en">English</option></select></x-field>
                </section>
                <section class="card card-pad grid sm:grid-cols-2 gap-4">
                    <x-field :label="__('Logo')" error="logo">
                        <div class="flex items-center gap-3">
                            @if ($logo)<img src="{{ $logo->temporaryUrl() }}" class="h-14 w-14 rounded-lg object-cover" alt="">@elseif ($b->logoUrl())<img src="{{ $b->logoUrl() }}" class="h-14 w-14 rounded-lg object-cover" alt="">@endif
                            <input type="file" wire:model="logo" accept="image/*" class="text-sm">
                        </div>
                    </x-field>
                    <x-field :label="__('Banner')" error="banner">
                        <div class="flex items-center gap-3">
                            @if ($banner)<img src="{{ $banner->temporaryUrl() }}" class="h-14 w-24 rounded-lg object-cover" alt="">@elseif ($b->bannerUrl())<img src="{{ $b->bannerUrl() }}" class="h-14 w-24 rounded-lg object-cover" alt="">@endif
                            <input type="file" wire:model="banner" accept="image/*" class="text-sm">
                        </div>
                    </x-field>
                </section>
                <section class="card card-pad">
                    <h2 class="section-title">{{ __('Opening hours') }}</h2>
                    <div class="mt-3 divide-hair">
                        @foreach ($hours as $d => $h)
                            <div class="flex items-center gap-3 py-2.5">
                                <span class="w-16 text-[15px] font-medium">{{ __('weekday.'.$d) }}</span>
                                <input type="time" wire:model="hours.{{ $d }}.open" class="input h-9 w-28" aria-label="{{ __('Opens') }}" @disabled($h['closed'] ?? false)>
                                <span class="text-muted">–</span>
                                <input type="time" wire:model="hours.{{ $d }}.close" class="input h-9 w-28" aria-label="{{ __('Closes') }}" @disabled($h['closed'] ?? false)>
                                <label class="ml-auto inline-flex items-center gap-2 text-sm"><input type="checkbox" wire:model.live="hours.{{ $d }}.closed" class="checkbox"> {{ __('Closed') }}</label>
                            </div>
                        @endforeach
                    </div>
                </section>
                <div class="flex justify-end"><button class="btn btn-primary" wire:loading.attr="disabled">{{ __('Save profile') }}</button></div>
            </form>
        @elseif ($tab === 'operations')
            <form wire:submit="saveOps" class="card card-pad space-y-5">
                <x-field :label="__('When is stock deducted for menu orders?')" for="sd">
                    <select id="sd" wire:model="ops.stock_deduction" class="input"><option value="on_complete">{{ __('When the order is completed') }}</option><option value="on_accept">{{ __('When the order is accepted') }}</option></select>
                </x-field>
                <label class="flex items-start justify-between gap-4 cursor-pointer">
                    <span><span class="block text-[15px] font-medium">{{ __('Allow selling below zero stock') }}</span><span class="block text-[13px] text-muted">{{ __('If off, items that are out of stock cannot be ordered.') }}</span></span>
                    <input type="checkbox" wire:model="ops.allow_negative_stock" class="checkbox mt-1">
                </label>
                <div class="grid sm:grid-cols-2 gap-4">
                    <x-field :label="__('Tax rate (%)')" for="tr" error="ops.tax_rate" :hint="__('Leave 0 if you do not charge VAT.')"><input id="tr" wire:model="ops.tax_rate" class="input tabular-nums" inputmode="decimal"></x-field>
                    <x-field :label="__('Prices')" for="ti"><select id="ti" wire:model="ops.tax_inclusive" class="input"><option value="1">{{ __('Include tax') }}</option><option value="0">{{ __('Exclude tax (added at checkout)') }}</option></select></x-field>
                </div>
                <div class="flex justify-end"><button class="btn btn-primary">{{ __('Save') }}</button></div>
            </form>
        @elseif ($tab === 'rate')
            <form wire:submit="saveRate" class="card card-pad space-y-4">
                <x-field :label="__('Riel per 1 US dollar')" for="rt" error="rate" :hint="__('Used to convert riel payments and expenses. Each transaction stores the rate used, so changing it never alters history.')">
                    <div class="flex gap-2"><input id="rt" wire:model="rate" class="input tabular-nums text-lg max-w-48" inputmode="decimal"><button class="btn btn-primary">{{ __('Update rate') }}</button></div>
                </x-field>
                @if ($rates->isEmpty())<p class="text-[15px] text-muted">{{ __('You have not set a rate yet — KBI is using a temporary default of :r. Please set your own.', ['r' => config('kbi.fallback_khr_per_usd')]) }}</p>@endif
                @if ($rates->isNotEmpty())
                    <ul class="divide-hair text-[15px] border-t border-line">
                        @foreach ($rates as $r)<li class="flex justify-between py-2.5"><span class="tabular-nums font-medium">{{ number_format((float) $r->khr_per_usd, 2) }} ៛</span><span class="text-muted">{{ local_time($r->effective_at) }} · {{ $r->setter?->name }}</span></li>@endforeach
                    </ul>
                @endif
            </form>
        @elseif ($tab === 'payments')
            <form wire:submit="savePayments" class="space-y-4">
                <section class="card card-pad">
                    <h2 class="section-title">{{ __('Accepted payment methods') }}</h2>
                    <div class="mt-3 divide-hair">
                        @foreach (config('kbi.payment_methods') as $key => $m)
                            <label class="flex items-center justify-between py-3 cursor-pointer"><span class="text-[15px]">{{ __($m['label']) }}</span>
                                <input type="checkbox" value="{{ $key }}" wire:model.live="pay.methods" class="checkbox" @disabled($key === 'cash')></label>
                        @endforeach
                    </div>
                </section>
                @if (in_array('khqr', $pay['methods'], true))
                    <section class="card card-pad space-y-4">
                        <h2 class="section-title">KHQR / Bakong</h2>
                        <div class="grid sm:grid-cols-2 gap-4">
                            <x-field :label="__('Bakong account ID')" for="kid" error="pay.khqr_account_id"><input id="kid" wire:model="pay.khqr_account_id" class="input" placeholder="name@bank"></x-field>
                            <x-field :label="__('Merchant name')" for="kmn"><input id="kmn" wire:model="pay.khqr_merchant_name" class="input"></x-field>
                        </div>
                        <p class="hint">{{ __('KHQR payments are recorded as pending. Staff confirm them on the order page with the bank reference after checking your Bakong or bank app. Automatic verification needs an authorised Bakong API integration.') }}</p>
                    </section>
                @endif
                @if (in_array('aba_payway', $pay['methods'], true))
                    <section class="card card-pad space-y-4">
                        <div class="flex items-center justify-between"><h2 class="section-title">ABA PayWay</h2><span class="badge">{{ __('Pending setup') }}</span></div>
                        <div class="grid sm:grid-cols-2 gap-4">
                            <x-field :label="__('Merchant ID')" for="pmid"><input id="pmid" wire:model="pay.payway_merchant_id" class="input"></x-field>
                            <x-field :label="__('API key')" for="pkey" error="paywayKey" :hint="$b->payway_api_key ? __('A key is saved (hidden). Enter a new one to replace it.') : null">
                                <input id="pkey" type="password" wire:model="paywayKey" class="input" autocomplete="off"></x-field>
                        </div>
                        <p class="hint">{{ __('Credentials are stored encrypted. Online card checkout through PayWay is not active until the KBI team enables the verified webhook integration for your merchant account; until then PayWay payments are confirmed manually.') }}</p>
                    </section>
                @endif
                <div class="flex justify-end"><button class="btn btn-primary">{{ __('Save') }}</button></div>
            </form>
        @elseif ($tab === 'notifications')
            <form wire:submit="saveNotifications" class="card card-pad space-y-4">
                <label class="flex items-center justify-between gap-4 cursor-pointer"><span><span class="block text-[15px] font-medium">{{ __('Telegram alerts for new orders') }}</span>
                    <span class="block text-[13px] text-muted">{{ __('QR and online orders are sent to your Telegram group.') }}</span></span><input type="checkbox" wire:model="notify.notify_telegram_orders" class="checkbox"></label>
                <x-field :label="__('Bot token')" for="tt" error="telegramToken" :hint="$b->telegram_bot_token ? __('A token is saved (hidden). Enter a new one to replace it.') : __('Create a bot with @BotFather and paste its token.')">
                    <input id="tt" type="password" wire:model="telegramToken" class="input" autocomplete="off"></x-field>
                <x-field :label="__('Chat ID')" for="tc" error="notify.telegram_chat_id" :hint="__('Your group or personal chat ID, e.g. -1001234567890.')"><input id="tc" wire:model="notify.telegram_chat_id" class="input tabular-nums"></x-field>
                <div class="flex justify-end gap-2">
                    <button type="button" wire:click="testTelegram" class="btn btn-secondary" @disabled(! $b->telegram_bot_token)>{{ __('Send test') }}</button>
                    <button class="btn btn-primary">{{ __('Save') }}</button>
                </div>
            </form>
        @elseif ($tab === 'branches')
            <div class="mb-3"><button wire:click="editBranch" class="btn btn-primary">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('Add branch') }}</button></div>
            <div class="card overflow-hidden"><ul class="divide-hair">
                @foreach ($branches as $br)
                    <li class="px-5 py-4 flex items-center gap-4 {{ $br->is_active ? '' : 'opacity-50' }}">
                        <div class="flex-1"><p class="font-medium">{{ $br->name }} @if ($br->is_main)<span class="badge ml-1">{{ __('Main') }}</span>@endif</p><p class="text-[13px] text-muted">{{ collect([$br->address, $br->phone])->filter()->implode(' · ') ?: '—' }}</p></div>
                        <button wire:click="editBranch({{ $br->id }})" class="btn btn-ghost btn-sm">{{ __('Edit') }}</button>
                        @unless ($br->is_main)<button wire:click="toggleBranch({{ $br->id }})" class="btn btn-ghost btn-sm">{{ $br->is_active ? __('Disable') : __('Enable') }}</button>@endunless
                    </li>
                @endforeach
            </ul></div>
        @elseif ($tab === 'plan')
            <section class="card card-pad mb-4">
                <p class="text-[13px] text-muted">{{ __('Current plan') }}</p>
                <p class="text-2xl font-bold mt-1">{{ $plan ? $plan->name() : __('No plan') }}</p>
                <p class="text-[15px] text-muted mt-1">
                    @if ($sub?->status === 'trialing' && ! $lapsed){{ __('Free trial until :d', ['d' => local_time($sub->trial_ends_at, 'd M Y')]) }}
                    @elseif ($lapsed && $sub && $sub->plan_id !== $plan?->id){{ __('Your :p plan has ended. Free-plan limits apply; your data is safe and exportable.', ['p' => $sub->plan->name()]) }}
                    @elseif ($sub?->current_period_end){{ __('Renews :d', ['d' => local_time($sub->current_period_end, 'd M Y')]) }}@endif
                </p>
                @if ($plan)
                    <dl class="mt-4 grid sm:grid-cols-3 gap-3">
                        @foreach ($usage as $key => $used)
                            @php($limit = app(\App\Services\EntitlementService::class)->limit($b, $key))
                            <div class="rounded-[var(--radius-md)] bg-mist p-3"><dt class="text-[13px] text-muted">{{ __(config("kbi.entitlements.$key.label")) }}</dt><dd class="font-semibold tabular-nums">{{ $used }} / {{ $limit ?? '∞' }}</dd></div>
                        @endforeach
                    </dl>
                @endif
            </section>
            <div class="grid sm:grid-cols-2 gap-3">
                @foreach ($plans as $p)
                    <div class="card card-pad {{ $plan?->id === $p->id ? 'ring-2 ring-ink' : '' }}">
                        <p class="font-semibold">{{ $p->name() }}</p>
                        <p class="text-2xl font-bold tabular-nums mt-1">{{ money($p->price_minor, $p->currency) }}<span class="text-sm font-normal text-muted"> / {{ trans_choice('month|:n months', $p->billing_period_months, ['n' => $p->billing_period_months]) }}</span></p>
                        @if ($plan?->id !== $p->id)<button wire:click="requestPlan({{ $p->id }})" class="btn btn-secondary btn-sm mt-3">{{ __('Request this plan') }}</button>@endif
                    </div>
                @endforeach
            </div>
            <p class="hint">{{ __('Plan changes are confirmed by the KBI team, who will send payment details. Exports stay available on every plan.') }}</p>
        @elseif ($tab === 'support')
            <section class="card card-pad space-y-4">
                <h2 class="section-title">{{ __('Allow KBI support to view your business') }}</h2>
                <p class="text-[15px] text-muted">{{ __('KBI staff cannot see your sales or finances. If you need help, you can allow read-only access for a limited time. Every view is logged.') }}</p>
                @if ($b->supportAccessActive())
                    <p class="text-[15px] flex items-center gap-2"><span class="dot bg-caution"></span>{{ __('Access granted until :d', ['d' => local_time($b->support_access_until)]) }}</p>
                    <button wire:click="grantSupport(0)" class="btn btn-danger">{{ __('Revoke access now') }}</button>
                @else
                    <div class="flex gap-2"><button wire:click="grantSupport(24)" class="btn btn-secondary">{{ __('Allow for 24 hours') }}</button><button wire:click="grantSupport(72)" class="btn btn-secondary">{{ __('Allow for 3 days') }}</button></div>
                @endif
            </section>
        @endif
        </div>
    </div>

    <x-modal wire:model="branchId" :title="__('Branch')">
        <form wire:submit="saveBranch" class="space-y-4">
            <x-field :label="__('Name')" for="bn" error="branch.name"><input id="bn" wire:model="branch.name" class="input"></x-field>
            <x-field :label="__('Address')" for="ba"><input id="ba" wire:model="branch.address" class="input"></x-field>
            <x-field :label="__('Phone')" for="bp"><input id="bp" wire:model="branch.phone" class="input"></x-field>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('branchId', null)">{{ __('Cancel') }}</button><button class="btn btn-primary">{{ __('Save') }}</button></div>
        </form>
    </x-modal>
</div>
