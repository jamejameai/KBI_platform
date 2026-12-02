<div>
    {{-- Full-width POS Header so both Menu and Current Sale cards align symmetrically below --}}
    <div class="flex items-center justify-between gap-3 mb-5">
        <div>
            <h1 id="pos-title" class="text-[24px] sm:text-[26px] font-bold tracking-[-0.025em] text-[#202522] leading-tight">{{ __('Point of sale') }}</h1>
        </div>
        @if ($branches->count() > 1)
            <select wire:model.live="branchId" class="input !h-10 w-auto" aria-label="{{ __('Branch') }}">
                @foreach ($branches as $br)<option value="{{ $br->id }}">{{ $br->name }}</option>@endforeach
            </select>
        @endif
    </div>

    <div class="grid lg:grid-cols-[1fr_380px] gap-5 items-stretch">
    {{-- Catalogue / Menu Card --}}
    <section class="card p-5 min-w-0 flex flex-col border border-[#E5E9E6] rounded-[16px]" aria-labelledby="pos-title">
        <label class="relative block">
            <span class="sr-only">{{ __('Search or scan') }}</span>
            <span class="absolute left-3.5 top-1/2 -translate-y-1/2 text-[#747E78]">{{ icon_svg('scan-barcode', 'h-4 w-4') }}</span>
            <input type="search" wire:model.live.debounce.250ms="search" class="input pl-10" placeholder="{{ __('Search or scan a barcode') }}" autofocus>
        </label>
        <div class="mt-3 flex gap-2 overflow-x-auto pb-1 -mx-1 px-1" role="tablist" aria-label="{{ __('Categories') }}">
            <button type="button" role="tab" wire:click="$set('category', '')" aria-selected="{{ $category === '' ? 'true' : 'false' }}"
                    class="h-9 px-4 rounded-full text-sm font-medium whitespace-nowrap transition-colors {{ $category === '' ? 'bg-[#168653] text-white' : 'bg-[#F3F5F4] text-[#202522] hover:bg-[#E5F1E9]' }}">{{ __('All') }}</button>
            @foreach ($categories as $c)
                <button type="button" role="tab" wire:click="$set('category', '{{ $c->id }}')" aria-selected="{{ $category === (string) $c->id ? 'true' : 'false' }}"
                        class="h-9 px-4 rounded-full text-sm font-medium whitespace-nowrap transition-colors {{ $category === (string) $c->id ? 'bg-[#168653] text-white' : 'bg-[#F3F5F4] text-[#202522] hover:bg-[#E5F1E9]' }}">{{ loc($c) }}</button>
            @endforeach
        </div>

        <div class="mt-4 grid grid-cols-2 sm:grid-cols-3 xl:grid-cols-4 gap-3 flex-1 content-start" wire:loading.class="opacity-60" wire:target="search,category">
            @forelse ($products as $p)
                <button type="button" wire:key="pp-{{ $p->id }}" wire:click="tapProduct({{ $p->id }})"
                        class="rounded-[14px] bg-white border border-[#E5E9E6] text-left overflow-hidden transition-all duration-[var(--duration-fast)] hover:border-[#168653] hover:-translate-y-0.5 active:scale-[0.98] focus-visible:ring-2 focus-visible:ring-[#168653]">
                    @if ($p->imageUrl())
                        <img src="{{ $p->imageUrl() }}" alt="" loading="lazy" class="aspect-[4/3] w-full object-cover bg-[#F3F5F4]">
                    @endif
                    <span class="block p-3">
                        <span class="block text-[14.5px] font-semibold text-[#202522] leading-snug line-clamp-2">{{ $p->name() }}</span>
                        <span class="mt-1 block text-[14px] font-medium tabular-nums text-[#168653]">{{ money($p->defaultVariant?->price_minor ?? 0) }}{{ $p->variants->count() > 1 ? '+' : '' }}</span>
                    </span>
                </button>
            @empty
                <div class="col-span-full rounded-[14px] bg-[#F3F5F4] border border-dashed border-[#E5E9E6]"><x-empty icon="package" :title="__('No products found')" :text="__('Add products first, or use a custom amount.')" /></div>
            @endforelse
        </div>
    </section>

    {{-- Cart / Current Sale Card (symmetrical height & alignment with Menu card) --}}
    <aside class="card flex flex-col border border-[#E5E9E6] rounded-[16px] lg:sticky lg:top-20 lg:min-h-[calc(100vh-11rem)] lg:max-h-[calc(100vh-6rem)]" aria-labelledby="cart-title">
        <div class="px-5 pt-5 pb-3 flex items-center justify-between">
            <h2 id="cart-title" class="section-title">{{ __('Current sale') }}</h2>
            <div class="flex gap-1">
                <button type="button" wire:click="$set('showCustom', true)" class="btn btn-ghost btn-sm">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('Custom') }}</button>
                @if ($cart)<button type="button" wire:click="clear" class="btn btn-ghost btn-sm" aria-label="{{ __('Clear sale') }}">{{ icon_svg('trash-2', 'h-4 w-4') }}</button>@endif
            </div>
        </div>

        @if ($lastOrder && ! $cart)
            <div class="mx-5 mb-3 rounded-[var(--radius-md)] bg-sage px-4 py-3 text-[15px] animate-[fade-up_var(--duration-base)_var(--ease-out)_both]">
                <p class="font-semibold">{{ __('Sale :n completed', ['n' => $lastOrder->displayNumber()]) }}</p>
                <div class="mt-2 flex gap-2">
                    <a href="{{ route('app.orders.receipt', $lastOrder) }}" target="_blank" class="btn btn-secondary btn-sm">{{ icon_svg('printer', 'h-4 w-4') }} {{ __('Receipt') }}</a>
                    <a href="{{ route('app.orders.show', $lastOrder) }}" wire:navigate class="btn btn-ghost btn-sm">{{ __('View') }}</a>
                </div>
            </div>
        @endif

        <div class="flex-1 overflow-y-auto px-5 min-h-24">
            @if ($preview['error'])<p class="error mb-2">{{ $preview['error'] }}</p>@endif
            @forelse ($preview['lines'] as $i => $l)
                <div class="flex items-start gap-3 py-3 {{ $i ? 'border-t border-line' : '' }}" wire:key="cl-{{ $cart[$i]['key'] ?? $i }}">
                    <div class="flex-1 min-w-0">
                        <p class="text-[15px] font-medium leading-snug">{{ app()->getLocale() === 'km' && $l['name_km'] ? $l['name_km'] : $l['name_en'] }}@if ($l['variant_name'])<span class="text-muted"> · {{ $l['variant_name'] }}</span>@endif</p>
                        @if ($l['modifiers'])<p class="text-[12.5px] text-muted">{{ collect($l['modifiers'])->pluck('option_name_en')->implode(', ') }}</p>@endif
                        <p class="text-[13px] text-muted tabular-nums">{{ money($l['unit_price_minor']) }}</p>
                    </div>
                    <div class="flex items-center gap-1">
                        <button type="button" wire:click="dec({{ $i }})" class="btn btn-secondary btn-icon !h-8 !w-8" aria-label="{{ __('Decrease') }}">{{ icon_svg('minus', 'h-4 w-4') }}</button>
                        <span class="w-7 text-center font-semibold tabular-nums" aria-live="polite">{{ $l['quantity'] }}</span>
                        <button type="button" wire:click="inc({{ $i }})" class="btn btn-secondary btn-icon !h-8 !w-8" aria-label="{{ __('Increase') }}">{{ icon_svg('plus', 'h-4 w-4') }}</button>
                    </div>
                    <p class="w-20 text-right font-semibold tabular-nums">{{ money($l['line_total_minor']) }}</p>
                </div>
            @empty
                @unless ($lastOrder)<p class="py-10 text-center text-[15px] text-muted">{{ __('Tap a product to add it.') }}</p>@endunless
            @endforelse
        </div>

        <div class="px-5 py-4 border-t border-line space-y-3">
            <div x-data="{ open: false }" class="relative">
                @if ($customer)
                    <div class="flex items-center justify-between text-[15px]"><span>{{ icon_svg('users', 'h-4 w-4 inline mr-1 text-muted') }} {{ $customer->name }}</span>
                        <button type="button" wire:click="$set('customerId', null)" class="text-sm text-muted underline">{{ __('Remove') }}</button></div>
                @else
                    <input wire:model.live.debounce.300ms="customerSearch" @focus="open = true" @click.outside="open = false" class="input h-10 text-sm" placeholder="{{ __('Add customer (optional)') }}" aria-label="{{ __('Customer') }}">
                    <div x-show="open && $wire.customerSearch.length" x-cloak class="pop absolute bottom-full mb-1 w-full p-1.5 max-h-56 overflow-y-auto z-20">
                        @forelse ($customers as $c)
                            <button type="button" wire:click="$set('customerId', {{ $c->id }})" @click="open = false" class="w-full text-left px-3 py-2 rounded-lg hover:bg-mist text-sm">{{ $c->name }} <span class="text-muted">{{ $c->phone }}</span></button>
                        @empty
                            <p class="px-3 py-2 text-sm text-muted">{{ __('No match. Add customers in Customers.') }}</p>
                        @endforelse
                    </div>
                @endif
            </div>
            @if ($canDiscount)
                <div class="flex items-center gap-3">
                    <label for="disc" class="text-[15px] text-muted flex-1">{{ __('Discount') }}</label>
                    <input id="disc" wire:model.live.debounce.400ms="discount" class="input h-9 w-28 text-right tabular-nums" inputmode="decimal" placeholder="0">
                </div>
            @endif
            <dl class="space-y-1 text-[15px]">
                @if ($discountMinor)<div class="flex justify-between text-muted"><dt>{{ __('Discount') }}</dt><dd class="tabular-nums">−{{ money($discountMinor) }}</dd></div>@endif
                @if ($tax)<div class="flex justify-between text-muted"><dt>{{ __('Tax') }}</dt><dd class="tabular-nums">{{ money($tax) }}</dd></div>@endif
                <div class="flex justify-between items-baseline"><dt class="font-semibold">{{ __('Total') }}</dt><dd class="text-2xl font-bold tabular-nums">{{ money($total) }}</dd></div>
                @if (tenant()->base_currency === 'USD')
                    <div class="flex justify-between text-[13px] text-muted"><dt>{{ __('In riel') }}</dt><dd class="tabular-nums">{{ money($totalKhr, 'KHR') }}</dd></div>
                @endif
            </dl>
            <button type="button" wire:click="openCheckout" class="btn btn-lg w-full bg-[#168653] text-white hover:bg-[#126B42]" @disabled(! $cart)>{{ __('Charge') }} {{ $cart ? money($total) : '' }}</button>
        </div>
    </aside>
    </div>

    {{-- Option picker --}}
    <x-modal wire:model="pickProductId" :title="$pick ? $pick->name() : ''">
        @if ($pick)
            <div class="space-y-5">
                @if ($pick->variants->count() > 1)
                    <fieldset>
                        <legend class="label">{{ __('Option') }}</legend>
                        <div class="grid grid-cols-2 gap-2">
                            @foreach ($pick->variants as $v)
                                <label class="flex items-center justify-between gap-2 p-3 rounded-[var(--radius-md)] ring-1 ring-inset ring-line cursor-pointer has-[:checked]:ring-2 has-[:checked]:ring-ink">
                                    <span class="text-[15px]">{{ loc($v) }}</span><span class="text-sm tabular-nums text-muted">{{ money($v->price_minor) }}</span>
                                    <input type="radio" wire:model="pickVariantId" value="{{ $v->id }}" class="sr-only">
                                </label>
                            @endforeach
                        </div>
                    </fieldset>
                @endif
                @foreach ($pick->modifierGroups as $g)
                    <fieldset>
                        <legend class="label">{{ loc($g) }} <span class="font-normal text-muted">{{ $g->min_select ? __('required') : __('optional') }}{{ $g->max_select > 1 ? ' · '.__('up to :n', ['n' => $g->max_select]) : '' }}</span></legend>
                        <div class="flex flex-wrap gap-2">
                            @foreach ($g->options as $opt)
                                <label class="inline-flex items-center gap-2 h-10 px-4 rounded-full ring-1 ring-inset ring-line cursor-pointer has-[:checked]:bg-ink has-[:checked]:text-white has-[:checked]:ring-ink transition-colors">
                                    <input type="checkbox" wire:model="pickModifiers" value="{{ $opt->id }}" class="sr-only">
                                    <span class="text-sm font-medium">{{ loc($opt) }}@if ($opt->price_delta_minor) +{{ money($opt->price_delta_minor) }}@endif</span>
                                </label>
                            @endforeach
                        </div>
                    </fieldset>
                @endforeach
                <button type="button" wire:click="confirmPick" class="btn btn-primary btn-lg w-full">{{ __('Add to sale') }}</button>
            </div>
        @endif
    </x-modal>

    <x-modal wire:model="showCustom" :title="__('Custom amount')">
        <form wire:submit="addCustom" class="space-y-4">
            <x-field :label="__('Description')" for="cn" error="customName"><input id="cn" wire:model="customName" class="input" required></x-field>
            <x-field :label="__('Price')" for="cp" error="customPrice"><input id="cp" wire:model="customPrice" class="input tabular-nums" inputmode="decimal" required></x-field>
            <button class="btn btn-primary w-full">{{ __('Add to sale') }}</button>
        </form>
    </x-modal>

    <x-modal wire:model="showCheckout" :title="__('Take payment')">
        <form wire:submit="checkout" class="space-y-4">
            <p class="text-3xl font-bold tabular-nums">{{ money($total) }}
                @if (tenant()->base_currency === 'USD')<span class="block text-[15px] font-normal text-muted">{{ money($totalKhr, 'KHR') }} · {{ __('rate :r', ['r' => number_format((float) $rate)]) }}</span>@endif</p>
            <div class="grid grid-cols-3 gap-2" role="radiogroup" aria-label="{{ __('Payment method') }}">
                @foreach (array_merge($methods, $canCredit ? ['credit'] : []) as $m)
                    <label class="grid place-items-center h-12 rounded-[var(--radius-md)] ring-1 ring-inset ring-line cursor-pointer text-sm font-semibold has-[:checked]:bg-ink has-[:checked]:text-white has-[:checked]:ring-ink transition-colors">
                        <input type="radio" wire:model.live="method" value="{{ $m }}" class="sr-only">{{ $m === 'credit' ? __('On credit') : __(config('kbi.payment_methods.'.$m.'.label')) }}
                    </label>
                @endforeach
            </div>
            @if ($method === 'credit')
                <x-field error="customerId"><p class="text-[15px]">{{ $customer ? __('Charge to :name’s debt book.', ['name' => $customer->name]) : __('Choose a customer in the sale panel first.') }}</p></x-field>
                <x-field :label="__('Due date (optional)')" for="due" error="dueDate"><input id="due" type="date" wire:model="dueDate" class="input"></x-field>
            @else
                <div class="grid grid-cols-3 gap-3">
                    <x-field class="col-span-2" :label="__('Amount received')" for="tend" error="tendered"><input id="tend" wire:model.live.debounce.300ms="tendered" class="input tabular-nums text-lg" inputmode="decimal"></x-field>
                    <x-field :label="__('Currency')" for="tc"><select id="tc" wire:model.live="tenderCurrency" class="input"><option>USD</option><option>KHR</option></select></x-field>
                </div>
                @if ($method === 'cash' && $change > 0)
                    <p class="rounded-[var(--radius-md)] bg-mist px-4 py-3 text-[15px]">{{ __('Change') }}: <strong class="tabular-nums">{{ money($change) }}</strong>
                        @if (tenant()->base_currency === 'USD')<span class="text-muted">· {{ money(\App\Support\Money::convert($change, 'USD', 'KHR', $rate), 'KHR') }}</span>@endif</p>
                @endif
                @if (in_array($method, ['bank_transfer', 'khqr', 'aba_payway'], true))
                    <x-field :label="__('Transaction reference')" for="ref" error="reference"
                             :hint="$method === 'bank_transfer' ? __('Required for bank transfers.') : __('KHQR / PayWay payments are saved as pending until verified on the order page.')">
                        <input id="ref" wire:model="reference" class="input">
                    </x-field>
                @endif
            @endif
            <button class="btn btn-primary btn-lg w-full" wire:loading.attr="disabled" wire:target="checkout">
                <span wire:loading.remove wire:target="checkout">{{ __('Complete sale') }}</span>
                <span wire:loading wire:target="checkout">{{ __('Saving…') }}</span>
            </button>
        </form>
    </x-modal>
</div>
