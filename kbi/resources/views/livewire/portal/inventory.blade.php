<div>
    <x-page-header :title="__('Inventory')" :subtitle="__('Every stock change is recorded with who, when and why.')">
        <x-slot:actions>
            @if ($branches->count() > 1)
                <select wire:model.live="branchId" class="input !h-10 w-auto" aria-label="{{ __('Branch') }}">
                    @foreach ($branches as $br)<option value="{{ $br->id }}">{{ $br->name }}</option>@endforeach
                </select>
            @endif
        </x-slot:actions>
    </x-page-header>

    <div class="segmented mb-5 max-w-full overflow-x-auto" role="tablist">
        @foreach (array_filter(['stock' => __('Stock'), 'movements' => __('History'), 'receive' => $canManage ? __('Receive stock') : null,
            'purchases' => __('Purchases'), 'transfer' => $canManage && $branches->count() > 1 ? __('Transfer') : null, 'suppliers' => __('Suppliers')]) as $k => $label)
            <button type="button" role="tab" wire:click="$set('tab', '{{ $k }}')" aria-selected="{{ $tab === $k ? 'true' : 'false' }}">{{ $label }}</button>
        @endforeach
    </div>

    @if (in_array($tab, ['stock', 'movements'], true))
        <label class="relative block mb-4 max-w-md">
            <span class="sr-only">{{ __('Search') }}</span>
            <span class="absolute left-3.5 top-1/2 -translate-y-1/2 text-muted">{{ icon_svg('search', 'h-4 w-4') }}</span>
            <input type="search" wire:model.live.debounce.300ms="search" class="input pl-10" placeholder="{{ __('Search products') }}">
        </label>
    @endif

    @if ($tab === 'stock')
        <div class="grid grid-cols-2 gap-3 mb-4 max-w-xl">
            <x-stat :label="__('Stock value (at cost)')" :value="money($valuation)" />
            <x-stat :label="__('Low on stock')" :value="$lowCount" />
        </div>
        <div class="card overflow-hidden">
            @if ($variants->isEmpty())
                <x-empty icon="boxes" :title="__('No stock-tracked products')" :text="__('Turn on “Track stock” for products you want to count.')" />
            @else
                <div class="overflow-x-auto"><table class="table">
                    <thead><tr><th>{{ __('Product') }}</th><th class="hidden sm:table-cell">{{ __('SKU') }}</th><th class="text-right">{{ __('In stock') }}</th>
                        <th class="text-right hidden md:table-cell">{{ __('Alert at') }}</th><th class="text-right hidden md:table-cell">{{ __('Unit cost') }}</th><th></th></tr></thead>
                    <tbody>
                    @foreach ($variants as $v)
                        @php($low = $v->low_stock_threshold !== null && (int) $v->stock <= $v->low_stock_threshold)
                        <tr wire:key="sv-{{ $v->id }}">
                            <td class="font-medium">{{ $v->label() }}</td>
                            <td class="hidden sm:table-cell text-muted tabular-nums">{{ $v->sku ?: '—' }}</td>
                            <td class="text-right tabular-nums font-semibold"><span class="inline-flex items-center gap-1.5">@if ($low)<span class="dot bg-caution"></span>@endif{{ (int) $v->stock }}</span></td>
                            <td class="text-right tabular-nums text-muted hidden md:table-cell">{{ $v->low_stock_threshold ?? '—' }}</td>
                            <td class="text-right tabular-nums text-muted hidden md:table-cell">{{ money($v->cost_minor) }}</td>
                            <td class="text-right">@if ($canManage)<button wire:click="startAdjust({{ $v->id }})" class="btn btn-secondary btn-sm">{{ __('Adjust') }}</button>@endif</td>
                        </tr>
                    @endforeach
                    </tbody>
                </table></div>
                <div class="px-4 py-3 border-t border-line">{{ $variants->links() }}</div>
            @endif
        </div>
    @elseif ($tab === 'movements')
        <div class="card overflow-hidden">
            @if ($movements->isEmpty())
                <x-empty icon="history" :title="__('No stock movements yet')" />
            @else
                <div class="overflow-x-auto"><table class="table">
                    <thead><tr><th>{{ __('When') }}</th><th>{{ __('Product') }}</th><th>{{ __('Type') }}</th><th class="text-right">{{ __('Change') }}</th><th class="text-right">{{ __('Balance') }}</th><th class="hidden md:table-cell">{{ __('By') }}</th></tr></thead>
                    <tbody>
                    @foreach ($movements as $m)
                        <tr>
                            <td class="text-muted tabular-nums whitespace-nowrap">{{ local_time($m->created_at, 'd M, H:i') }}</td>
                            <td>{{ $m->variant?->label() }}@if ($m->note)<span class="block text-[12.5px] text-muted">{{ $m->note }}</span>@endif</td>
                            <td><span class="badge">{{ __('movement.'.$m->type) }}</span></td>
                            <td class="text-right tabular-nums font-semibold {{ $m->quantity > 0 ? 'text-positive' : 'text-negative' }}">{{ $m->quantity > 0 ? '+' : '' }}{{ $m->quantity }}</td>
                            <td class="text-right tabular-nums">{{ $m->balance_after }}</td>
                            <td class="hidden md:table-cell text-muted">{{ $m->user?->name ?? __('System') }}</td>
                        </tr>
                    @endforeach
                    </tbody>
                </table></div>
                <div class="px-4 py-3 border-t border-line">{{ $movements->links() }}</div>
            @endif
        </div>
    @elseif ($tab === 'receive')
        <form wire:submit="receive" class="card card-pad space-y-5 max-w-3xl">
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
            <label class="flex items-center gap-2 text-[15px]"><input type="checkbox" wire:model="purchase.paid" class="checkbox"> {{ __('Paid now (records a cash outflow)') }}</label>
            <p class="hint">{{ __('Purchases update stock and the average cost price. They are not counted as expenses — their cost is counted when the goods are sold.') }}</p>
            <div class="flex justify-end"><button class="btn btn-primary" wire:loading.attr="disabled">{{ __('Receive stock') }}</button></div>
        </form>
    @elseif ($tab === 'purchases')
        <div class="card overflow-hidden">
            @if ($purchases->isEmpty())
                <x-empty icon="truck" :title="__('No purchases yet')" :text="__('Use “Receive stock” when goods arrive from a supplier.')" />
            @else
                <div class="overflow-x-auto"><table class="table">
                    <thead><tr><th>{{ __('Date') }}</th><th>{{ __('Supplier') }}</th><th class="hidden sm:table-cell">{{ __('Reference') }}</th><th class="text-right">{{ __('Items') }}</th><th class="text-right">{{ __('Total') }}</th><th class="hidden sm:table-cell">{{ __('Paid') }}</th></tr></thead>
                    <tbody>
                    @foreach ($purchases as $p)
                        <tr><td class="tabular-nums text-muted">{{ local_time($p->received_at, 'd M Y') }}</td><td>{{ $p->supplier?->name ?? '—' }}</td>
                            <td class="hidden sm:table-cell text-muted">{{ $p->reference ?: '—' }}</td><td class="text-right tabular-nums">{{ $p->items_count }}</td>
                            <td class="text-right tabular-nums font-medium">{{ money($p->total_minor, $p->currency) }}</td>
                            <td class="hidden sm:table-cell">{{ $p->paid ? __('Yes') : __('No') }}</td></tr>
                    @endforeach
                    </tbody>
                </table></div>
                <div class="px-4 py-3 border-t border-line">{{ $purchases->links() }}</div>
            @endif
        </div>
    @elseif ($tab === 'transfer')
        <form wire:submit="doTransfer" class="card card-pad space-y-4 max-w-xl">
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
            <div class="flex justify-end"><button class="btn btn-primary">{{ __('Transfer') }}</button></div>
        </form>
    @elseif ($tab === 'suppliers')
        @if ($canManage)<div class="mb-3"><button wire:click="editSupplier" class="btn btn-primary">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('Add supplier') }}</button></div>@endif
        <div class="card overflow-hidden">
            @if ($suppliers->isEmpty())
                <x-empty icon="truck" :title="__('No suppliers yet')" />
            @else
                <ul class="divide-hair">
                    @foreach ($suppliers as $s)
                        <li class="px-5 py-4 flex items-center gap-4">
                            <div class="flex-1 min-w-0"><p class="font-medium">{{ $s->name }}</p><p class="text-[13px] text-muted">{{ collect([$s->contact_person, $s->phone, trans_choice(':n purchase|:n purchases', $s->purchases_count, ['n' => $s->purchases_count])])->filter()->implode(' · ') }}</p></div>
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
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('adjustVariant', null)">{{ __('Cancel') }}</button><button class="btn btn-primary">{{ __('Save') }}</button></div>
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
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('showSupplier', false)">{{ __('Cancel') }}</button><button class="btn btn-primary">{{ __('Save') }}</button></div>
        </form>
    </x-modal>
</div>
