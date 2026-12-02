<div class="kbi-dash">
    {{-- Header & Actions --}}
    <header class="flex flex-col sm:flex-row sm:items-center justify-between gap-4 pb-5">
        <div>
            <h1 class="text-[26px] sm:text-[28px] font-bold tracking-[-0.025em] text-[#202522] leading-tight">
                {{ __('Inventory') }}
            </h1>
            <p class="mt-1 text-[14px] text-[#747E78]">
                {{ __('Every stock change is recorded with who, when and why.') }}
            </p>
        </div>

        <div class="flex items-center flex-wrap gap-2.5">
            @if ($branches->count() > 1)
                <select wire:model.live="branchId" class="input !h-10 w-auto !rounded-[11px]" aria-label="{{ __('Branch') }}">
                    @foreach ($branches as $br)<option value="{{ $br->id }}">{{ $br->name }}</option>@endforeach
                </select>
            @endif

            <button type="button" wire:click="exportCsv"
                    class="inline-flex items-center gap-2 h-10 px-4 rounded-[11px] text-[13.5px] font-semibold bg-white text-[#202522] border border-[#E5E9E6] hover:border-[#CFD8D3] hover:bg-[#F3F5F4] transition-colors cursor-pointer">
                {{ icon_svg('download', 'h-4 w-4 text-[#747E78]') }}
                <span>{{ __('Export CSV') }}</span>
            </button>

            @if ($canManage)
                <button type="button" wire:click="$set('tab', 'receive')"
                        class="inline-flex items-center gap-2 h-10 px-4 rounded-[11px] text-[13.5px] font-semibold bg-[#168653] text-white hover:bg-[#126B42] transition-colors cursor-pointer">
                    {{ icon_svg('plus', 'h-4 w-4') }}
                    <span>{{ __('Receive Stock') }}</span>
                </button>
            @endif
        </div>
    </header>

    {{-- Sub-tabs with Full-Width Bottom Border & Active Indicator Line --}}
    <div class="border-b border-[#E5E9E6] mb-6 overflow-x-auto" role="tablist" aria-label="{{ __('Inventory sections') }}">
        <div class="flex items-center gap-6 min-w-max">
            @foreach (array_filter([
                'stock' => __('Stock'),
                'movements' => __('History'),
                'receive' => $canManage ? __('Receive stock') : null,
                'purchases' => __('Purchases'),
                'transfer' => $canManage && $branches->count() > 1 ? __('Transfer') : null,
                'suppliers' => __('Suppliers'),
            ]) as $k => $label)
                <button type="button" role="tab"
                        wire:click="$set('tab', '{{ $k }}')"
                        aria-selected="{{ $tab === $k ? 'true' : 'false' }}"
                        class="relative pb-3 text-[14px] whitespace-nowrap transition-colors cursor-pointer {{ $tab === $k ? 'font-semibold text-[#168653]' : 'font-medium text-[#747E78] hover:text-[#202522]' }}">
                    {{ $label }}
                    @if ($tab === $k)
                        <span class="absolute inset-x-0 -bottom-px h-[2.5px] rounded-full bg-[#168653]"></span>
                    @endif
                </button>
            @endforeach
        </div>
    </div>

    @if ($tab === 'stock')
        {{-- 3-Column KPI Cards --}}
        <div class="grid grid-cols-1 sm:grid-cols-3 gap-4 mb-5">
            <div class="dash-card p-5 flex items-start justify-between gap-3">
                <div>
                    <p class="text-[13px] font-medium text-[#747E78]">{{ __('Stock Value (at cost)') }}</p>
                    <p class="mt-2.5 text-[26px] font-bold tracking-[-0.025em] tabular-nums text-[#202522] leading-none">
                        {{ money($valuation) }}
                    </p>
                    <p class="mt-2 text-[12px] text-[#747E78]">{{ __('Current branch valuation') }}</p>
                </div>
                <span class="dash-kpi-icon">
                    {{ icon_svg('wallet', 'h-[18px] w-[18px]') }}
                </span>
            </div>

            <button type="button" wire:click="toggleLowStockFilter"
                    class="dash-card dash-card--interactive p-5 flex items-start justify-between gap-3 text-left cursor-pointer {{ $statusFilter === 'low' ? '!border-[#168653] ring-2 ring-[#168653]/15 bg-[#F0F7F2]/50' : '' }}">
                <div>
                    <p class="text-[13px] font-medium text-[#747E78]">{{ __('Low on Stock') }}</p>
                    <p class="mt-2.5 text-[26px] font-bold tracking-[-0.025em] tabular-nums leading-none {{ $lowCount > 0 ? 'text-[#C4570A]' : 'text-[#168653]' }}">
                        {{ number_format($lowCount) }}
                    </p>
                    <p class="mt-2 text-[12px] text-[#168653] font-medium">
                        {{ $statusFilter === 'low' ? __('Showing low-stock items · Clear') : __('Click to filter low-stock items') }}
                    </p>
                </div>
                <span class="dash-kpi-icon {{ $lowCount > 0 ? '!text-[#C4570A]' : '' }}">
                    {{ icon_svg('triangle-alert', 'h-[20px] w-[20px]') }}
                </span>
            </button>

            <div class="dash-card p-5 flex items-start justify-between gap-3">
                <div>
                    <p class="text-[13px] font-medium text-[#747E78]">{{ __('Total SKUs') }}</p>
                    <p class="mt-2.5 text-[26px] font-bold tracking-[-0.025em] tabular-nums text-[#202522] leading-none">
                        {{ number_format($totalSkus) }}
                    </p>
                    <p class="mt-2 text-[12px] text-[#747E78]">{{ __('Active stock-tracked variants') }}</p>
                </div>
                <span class="dash-kpi-icon dash-kpi-icon--gray">
                    {{ icon_svg('boxes', 'h-[18px] w-[18px]') }}
                </span>
            </div>
        </div>

        {{-- Combined Search & Stock Status Filter Bar --}}
        <div class="flex flex-col sm:flex-row items-stretch sm:items-center gap-3 mb-4">
            <label class="relative block flex-1 max-w-md">
                <span class="sr-only">{{ __('Search by product name or SKU') }}</span>
                <span class="absolute left-3.5 top-1/2 -translate-y-1/2 text-[#747E78]">{{ icon_svg('search', 'h-4 w-4') }}</span>
                <input type="search" wire:model.live.debounce.300ms="search"
                       class="w-full h-10 pl-10 pr-3.5 rounded-[11px] bg-white border border-[#E5E9E6] text-[13.5px] text-[#202522] placeholder:text-[#747E78] focus:border-[#168653] focus:outline-none transition-colors"
                       placeholder="{{ __('Search by product name or SKU...') }}">
            </label>

            <div class="flex items-center gap-2">
                <label for="inv-status-filter" class="sr-only">{{ __('Stock status') }}</label>
                <select id="inv-status-filter" wire:model.live="statusFilter"
                        class="h-10 px-3.5 rounded-[11px] bg-white border border-[#E5E9E6] text-[13.5px] font-medium text-[#202522] focus:border-[#168653] focus:outline-none cursor-pointer">
                    <option value="all">{{ __('All Statuses') }}</option>
                    <option value="in">{{ __('In Stock') }}</option>
                    <option value="low">{{ __('Low Stock') }}</option>
                    <option value="out">{{ __('Out of Stock') }}</option>
                </select>
            </div>
        </div>

        {{-- Stock Table --}}
        <div class="dash-card overflow-hidden" wire:loading.class="opacity-60" wire:target="search,statusFilter,branchId,toggleLowStockFilter">
            @if ($variants->isEmpty())
                <x-empty icon="boxes" :title="$search !== '' || $statusFilter !== 'all' ? __('No matching stock items') : __('No stock-tracked products')"
                         :text="$search !== '' || $statusFilter !== 'all' ? __('Try clearing your search or status filter.') : __('Turn on “Track stock” for products you want to count.')" />
            @else
                <div class="overflow-x-auto">
                    <table class="dash-table">
                        <thead>
                            <tr>
                                <th>{{ __('Product') }}</th>
                                <th class="hidden sm:table-cell">{{ __('SKU') }}</th>
                                <th class="text-right">{{ __('In stock') }}</th>
                                <th class="text-right hidden md:table-cell">{{ __('Alert at') }}</th>
                                <th class="text-right hidden md:table-cell">{{ __('Unit cost') }}</th>
                                <th class="text-right hidden lg:table-cell">{{ __('Total Value') }}</th>
                                <th class="text-right">{{ __('Action') }}</th>
                            </tr>
                        </thead>
                        <tbody>
                        @foreach ($variants as $v)
                            @php
                                $qty = (int) $v->stock;
                                $isOut = $qty <= 0;
                                $isLow = ! $isOut && $v->low_stock_threshold !== null && $qty <= $v->low_stock_threshold;
                                $totalVal = max(0, $qty) * $v->cost_minor;
                                $label = $v->label();
                                $initials = collect(preg_split('/\s+/', trim($label)))->filter()->take(2)->map(fn ($w) => mb_strtoupper(mb_substr($w, 0, 1)))->implode('');
                                $imgUrl = $v->product?->imageUrl();
                            @endphp
                            <tr wire:key="sv-{{ $v->id }}">
                                <td>
                                    <div class="flex items-center gap-3 min-w-0">
                                        @if ($imgUrl)
                                            <img src="{{ $imgUrl }}" alt="" class="h-9 w-9 rounded-[9px] object-cover border border-[#E5E9E6] shrink-0" />
                                        @else
                                            <span class="h-9 w-9 rounded-[9px] bg-[#E5F1E9] text-[#168653] text-[12px] font-bold flex items-center justify-center shrink-0">
                                                {{ $initials ?: 'P' }}
                                            </span>
                                        @endif
                                        <span class="font-semibold text-[#202522] truncate max-w-[220px]">{{ $label }}</span>
                                    </div>
                                </td>
                                <td class="hidden sm:table-cell">
                                    @if ($v->sku)
                                        <span class="inline-flex items-center px-2 py-0.5 rounded-[7px] font-mono text-[12px] bg-[#F3F5F4] border border-[#E5E9E6] text-[#202522]">
                                            {{ $v->sku }}
                                        </span>
                                    @else
                                        <span class="text-[#747E78]">—</span>
                                    @endif
                                </td>
                                <td class="text-right tabular-nums">
                                    <div class="inline-flex items-center justify-end gap-2">
                                        <span class="font-semibold text-[#202522]">{{ number_format($qty) }}</span>
                                        @if ($isOut)
                                            <span class="inline-flex items-center px-2 py-0.5 rounded-full text-[11px] font-semibold bg-[#FEF2F2] text-[#DC2626]">
                                                {{ __('Out of Stock') }}
                                            </span>
                                        @elseif ($isLow)
                                            <span class="inline-flex items-center px-2 py-0.5 rounded-full text-[11px] font-semibold bg-[#FFF7ED] text-[#C4570A]">
                                                {{ __('Low Stock') }}
                                            </span>
                                        @else
                                            <span class="inline-flex items-center px-2 py-0.5 rounded-full text-[11px] font-semibold bg-[#E5F1E9] text-[#168653]">
                                                {{ __('In Stock') }}
                                            </span>
                                        @endif
                                    </div>
                                </td>
                                <td class="text-right tabular-nums text-[#747E78] hidden md:table-cell">{{ $v->low_stock_threshold ?? '—' }}</td>
                                <td class="text-right tabular-nums text-[#747E78] hidden md:table-cell">{{ money($v->cost_minor) }}</td>
                                <td class="text-right tabular-nums font-semibold text-[#202522] hidden lg:table-cell">{{ money($totalVal) }}</td>
                                <td class="text-right">
                                    @if ($canManage)
                                        <button type="button" wire:click="startAdjust({{ $v->id }})"
                                                class="inline-flex items-center h-8 px-3 rounded-[9px] text-[12.5px] font-semibold bg-white text-[#202522] border border-[#E5E9E6] hover:border-[#168653] hover:text-[#168653] hover:bg-[#F0F7F2] transition-colors cursor-pointer">
                                            {{ __('Adjust') }}
                                        </button>
                                    @endif
                                </td>
                            </tr>
                        @endforeach
                        </tbody>
                    </table>
                </div>
                @if ($variants->hasPages())
                    <div class="px-5 py-3 border-t border-[#E5E9E6]">{{ $variants->links() }}</div>
                @endif
            @endif
        </div>

    @elseif ($tab === 'movements')
        <label class="relative block mb-4 max-w-md">
            <span class="sr-only">{{ __('Search') }}</span>
            <span class="absolute left-3.5 top-1/2 -translate-y-1/2 text-[#747E78]">{{ icon_svg('search', 'h-4 w-4') }}</span>
            <input type="search" wire:model.live.debounce.300ms="search"
                   class="w-full h-10 pl-10 pr-3.5 rounded-[11px] bg-white border border-[#E5E9E6] text-[13.5px] text-[#202522] placeholder:text-[#747E78] focus:border-[#168653] focus:outline-none"
                   placeholder="{{ __('Search products') }}">
        </label>
        <div class="dash-card overflow-hidden">
            @if ($movements->isEmpty())
                <x-empty icon="history" :title="__('No stock movements yet')" />
            @else
                <div class="overflow-x-auto"><table class="dash-table">
                    <thead><tr><th>{{ __('When') }}</th><th>{{ __('Product') }}</th><th>{{ __('Type') }}</th><th class="text-right">{{ __('Change') }}</th><th class="text-right">{{ __('Balance') }}</th><th class="hidden md:table-cell">{{ __('By') }}</th></tr></thead>
                    <tbody>
                    @foreach ($movements as $m)
                        <tr>
                            <td class="text-[#747E78] tabular-nums whitespace-nowrap">{{ local_time($m->created_at, 'd M, H:i') }}</td>
                            <td class="font-medium">{{ $m->variant?->label() }}@if ($m->note)<span class="block text-[12px] text-[#747E78] font-normal">{{ $m->note }}</span>@endif</td>
                            <td><span class="dash-pill dash-pill--gray">{{ __('movement.'.$m->type) }}</span></td>
                            <td class="text-right tabular-nums font-semibold {{ $m->quantity > 0 ? 'text-[#168653]' : 'text-[#DC2626]' }}">{{ $m->quantity > 0 ? '+' : '' }}{{ $m->quantity }}</td>
                            <td class="text-right tabular-nums font-medium">{{ $m->balance_after }}</td>
                            <td class="hidden md:table-cell text-[#747E78]">{{ $m->user?->name ?? __('System') }}</td>
                        </tr>
                    @endforeach
                    </tbody>
                </table></div>
                @if ($movements->hasPages())
                    <div class="px-5 py-3 border-t border-[#E5E9E6]">{{ $movements->links() }}</div>
                @endif
            @endif
        </div>

    @elseif ($tab === 'receive')
        <form wire:submit="receive" class="dash-card p-6 space-y-5 max-w-3xl">
            <div class="grid sm:grid-cols-3 gap-4">
                <x-field :label="__('Supplier')" for="sup"><select id="sup" wire:model="purchase.supplier_id" class="input"><option value="">{{ __('None') }}</option>
                    @foreach ($suppliersList as $s)<option value="{{ $s->id }}">{{ $s->name }}</option>@endforeach</select></x-field>
                <x-field :label="__('Invoice / reference')" for="pref" error="purchase.reference"><input id="pref" wire:model="purchase.reference" class="input"></x-field>
                <x-field :label="__('Currency')" for="pcur"><select id="pcur" wire:model="purchase.currency" class="input"><option>USD</option><option>KHR</option></select></x-field>
            </div>
            <div class="space-y-3">
                @foreach ($lines as $i => $l)
                    <div class="grid grid-cols-[1fr_90px_110px_auto] gap-2 items-end" wire:key="pl-{{ $i }}">
                        <x-field :label="$i === 0 ? __('Product') : null" error="lines.{{ $i }}.variant_id">
                            <select wire:model="lines.{{ $i }}.variant_id" class="input" aria-label="{{ __('Product') }}"><option value="">{{ __('Choose…') }}</option>
                                @foreach ($variantOptions as $v)<option value="{{ $v->id }}">{{ $v->label() }}</option>@endforeach</select>
                        </x-field>
                        <x-field :label="$i === 0 ? __('Qty') : null" error="lines.{{ $i }}.quantity"><input wire:model="lines.{{ $i }}.quantity" type="number" min="1" class="input tabular-nums" aria-label="{{ __('Quantity') }}"></x-field>
                        <x-field :label="$i === 0 ? __('Unit cost') : null" error="lines.{{ $i }}.unit_cost"><input wire:model="lines.{{ $i }}.unit_cost" class="input tabular-nums" inputmode="decimal" aria-label="{{ __('Unit cost') }}"></x-field>
                        <button type="button" wire:click="removeLine({{ $i }})" class="btn btn-ghost btn-icon" aria-label="{{ __('Remove line') }}">{{ icon_svg('x', 'h-4 w-4') }}</button>
                    </div>
                @endforeach
                <button type="button" wire:click="addLine" class="btn btn-secondary btn-sm">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('Add line') }}</button>
            </div>
            <label class="flex items-center gap-2 text-[14.5px]"><input type="checkbox" wire:model="purchase.paid" class="checkbox"> {{ __('Paid now (records a cash outflow)') }}</label>
            <p class="hint">{{ __('Purchases update stock and the average cost price. They are not counted as expenses — their cost is counted when the goods are sold.') }}</p>
            <div class="flex justify-end"><button class="btn bg-[#168653] text-white hover:bg-[#126B42]" wire:loading.attr="disabled">{{ __('Receive stock') }}</button></div>
        </form>

    @elseif ($tab === 'purchases')
        <div class="dash-card overflow-hidden">
            @if ($purchases->isEmpty())
                <x-empty icon="truck" :title="__('No purchases yet')" :text="__('Use “Receive stock” when goods arrive from a supplier.')" />
            @else
                <div class="overflow-x-auto"><table class="dash-table">
                    <thead><tr><th>{{ __('Date') }}</th><th>{{ __('Supplier') }}</th><th class="hidden sm:table-cell">{{ __('Reference') }}</th><th class="text-right">{{ __('Items') }}</th><th class="text-right">{{ __('Total') }}</th><th class="hidden sm:table-cell">{{ __('Paid') }}</th></tr></thead>
                    <tbody>
                    @foreach ($purchases as $p)
                        <tr><td class="tabular-nums text-[#747E78]">{{ local_time($p->received_at, 'd M Y') }}</td><td class="font-medium">{{ $p->supplier?->name ?? '—' }}</td>
                            <td class="hidden sm:table-cell text-[#747E78]">{{ $p->reference ?: '—' }}</td><td class="text-right tabular-nums">{{ $p->items_count }}</td>
                            <td class="text-right tabular-nums font-semibold">{{ money($p->total_minor, $p->currency) }}</td>
                            <td class="hidden sm:table-cell"><span class="dash-pill {{ $p->paid ? 'dash-pill--green' : 'dash-pill--gray' }}">{{ $p->paid ? __('Yes') : __('No') }}</span></td></tr>
                    @endforeach
                    </tbody>
                </table></div>
                @if ($purchases->hasPages())
                    <div class="px-5 py-3 border-t border-[#E5E9E6]">{{ $purchases->links() }}</div>
                @endif
            @endif
        </div>

    @elseif ($tab === 'transfer')
        <form wire:submit="doTransfer" class="dash-card p-6 space-y-4 max-w-xl">
            <x-field :label="__('Product')" for="tv" error="transfer.variant_id"><select id="tv" wire:model="transfer.variant_id" class="input"><option value="">{{ __('Choose…') }}</option>
                @foreach ($variantOptions as $v)<option value="{{ $v->id }}">{{ $v->label() }}</option>@endforeach</select></x-field>
            <div class="grid grid-cols-2 gap-4">
                <x-field :label="__('From')" for="tf" error="transfer.from"><select id="tf" wire:model="transfer.from" class="input"><option value="">—</option>@foreach ($branches as $br)<option value="{{ $br->id }}">{{ $br->name }}</option>@endforeach</select></x-field>
                <x-field :label="__('To')" for="tt" error="transfer.to"><select id="tt" wire:model="transfer.to" class="input"><option value="">—</option>@foreach ($branches as $br)<option value="{{ $br->id }}">{{ $br->name }}</option>@endforeach</select></x-field>
            </div>
            <div class="grid grid-cols-2 gap-4">
                <x-field :label="__('Quantity')" for="tq" error="transfer.quantity"><input id="tq" type="number" min="1" wire:model="transfer.quantity" class="input tabular-nums"></x-field>
                <x-field :label="__('Note')" for="tn"><input id="tn" wire:model="transfer.note" class="input"></x-field>
            </div>
            <div class="flex justify-end"><button class="btn bg-[#168653] text-white hover:bg-[#126B42]">{{ __('Transfer') }}</button></div>
        </form>

    @elseif ($tab === 'suppliers')
        @if ($canManage)<div class="mb-4"><button wire:click="editSupplier" class="btn bg-[#168653] text-white hover:bg-[#126B42]">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('Add supplier') }}</button></div>@endif
        <div class="dash-card overflow-hidden">
            @if ($suppliers->isEmpty())
                <x-empty icon="truck" :title="__('No suppliers yet')" />
            @else
                <ul class="divide-y divide-[#EEF1EF]">
                    @foreach ($suppliers as $s)
                        <li class="px-5 py-4 flex items-center gap-4 hover:bg-[#F0F7F2] transition-colors">
                            <div class="flex-1 min-w-0"><p class="font-semibold text-[#202522]">{{ $s->name }}</p><p class="text-[13px] text-[#747E78]">{{ collect([$s->contact_person, $s->phone, trans_choice(':n purchase|:n purchases', $s->purchases_count, ['n' => $s->purchases_count])])->filter()->implode(' · ') }}</p></div>
                            @if ($s->phone)<a href="tel:{{ $s->phone }}" class="btn btn-ghost btn-icon btn-sm" aria-label="{{ __('Call') }}">{{ icon_svg('phone', 'h-4 w-4') }}</a>@endif
                            @if ($canManage)
                                <button wire:click="editSupplier({{ $s->id }})" class="btn btn-ghost btn-icon btn-sm" aria-label="{{ __('Edit') }}">{{ icon_svg('pencil', 'h-4 w-4') }}</button>
                                <button wire:click="deleteSupplier({{ $s->id }})" wire:confirm="{{ __('Remove this supplier? Past purchases are kept.') }}" class="btn btn-ghost btn-icon btn-sm" aria-label="{{ __('Remove') }}">{{ icon_svg('trash-2', 'h-4 w-4') }}</button>
                            @endif
                        </li>
                    @endforeach
                </ul>
            @endif
        </div>
    @endif

    <x-modal wire:model="adjustVariant" :title="__('Adjust stock')">
        <form wire:submit="saveAdjust" class="space-y-4">
            <x-field :label="__('Counted quantity')" for="aq" error="adjustQty" :hint="__('Enter the actual number on the shelf. The difference is recorded as an adjustment.')">
                <input id="aq" type="number" wire:model="adjustQty" class="input tabular-nums text-lg"></x-field>
            <x-field :label="__('Reason')" for="ar" error="adjustReason"><input id="ar" wire:model="adjustReason" class="input" placeholder="{{ __('Stock count, damaged, expired…') }}"></x-field>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('adjustVariant', null)">{{ __('Cancel') }}</button><button class="btn bg-[#168653] text-white hover:bg-[#126B42]">{{ __('Save') }}</button></div>
        </form>
    </x-modal>

    <x-modal wire:model="showSupplier" :title="$supplierId ? __('Edit supplier') : __('Add supplier')">
        <form wire:submit="saveSupplier" class="space-y-4">
            <x-field :label="__('Name')" for="sn" error="supplier.name"><input id="sn" wire:model="supplier.name" class="input"></x-field>
            <div class="grid grid-cols-2 gap-4">
                <x-field :label="__('Contact person')" for="sc"><input id="sc" wire:model="supplier.contact_person" class="input"></x-field>
                <x-field :label="__('Phone')" for="sp"><input id="sp" wire:model="supplier.phone" class="input" type="tel"></x-field>
            </div>
            <x-field :label="__('Address')" for="sa"><input id="sa" wire:model="supplier.address" class="input"></x-field>
            <x-field :label="__('Note')" for="snote"><textarea id="snote" wire:model="supplier.note" class="input"></textarea></x-field>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('showSupplier', false)">{{ __('Cancel') }}</button><button class="btn bg-[#168653] text-white hover:bg-[#126B42]">{{ __('Save') }}</button></div>
        </form>
    </x-modal>
</div>
