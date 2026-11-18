<div>
    <x-page-header :title="__('Products')" :subtitle="__('Everything you sell — goods, drinks, dishes and services.')">
        <x-slot:actions>
            <a href="{{ route('app.products.export') }}" class="btn btn-secondary">{{ icon_svg('download', 'h-4 w-4') }} {{ __('Export') }}</a>
            @if ($canManage)
                <button type="button" wire:click="$set('showImport', true)" class="btn btn-secondary">{{ icon_svg('upload', 'h-4 w-4') }} {{ __('Import') }}</button>
                <a href="{{ route('app.products.create') }}" wire:navigate class="btn btn-primary">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('Add product') }}</a>
            @endif
        </x-slot:actions>
    </x-page-header>

    <div class="flex flex-col sm:flex-row gap-3 mb-4">
        <label class="relative flex-1">
            <span class="sr-only">{{ __('Search products') }}</span>
            <span class="absolute left-3.5 top-1/2 -translate-y-1/2 text-muted">{{ icon_svg('search', 'h-4 w-4') }}</span>
            <input type="search" wire:model.live.debounce.300ms="search" class="input pl-10" placeholder="{{ __('Search by name, SKU or barcode') }}">
        </label>
        <select wire:model.live="category" class="input sm:w-48" aria-label="{{ __('Category') }}">
            <option value="">{{ __('All categories') }}</option>
            @foreach ($categories as $c)<option value="{{ $c->id }}">{{ loc($c) }}</option>@endforeach
        </select>
        <select wire:model.live="sort" class="input sm:w-40" aria-label="{{ __('Sort') }}">
            <option value="name">{{ __('Name') }}</option><option value="newest">{{ __('Newest') }}</option><option value="stock">{{ __('Lowest stock') }}</option>
        </select>
        <div class="segmented self-start" role="tablist">
            <button type="button" role="tab" wire:click="$set('status', 'active')" aria-selected="{{ $status === 'active' ? 'true' : 'false' }}">{{ __('Active') }}</button>
            <button type="button" role="tab" wire:click="$set('status', 'archived')" aria-selected="{{ $status === 'archived' ? 'true' : 'false' }}">{{ __('Archived') }}</button>
        </div>
    </div>

    <div class="card overflow-hidden" wire:loading.class="opacity-60" wire:target="search,category,status,sort">
        @if ($products->isEmpty())
            <x-empty icon="package" :title="$search ? __('No products match your search') : __('No products yet')"
                     :text="$search ? null : __('Add products one by one or import a CSV file from Excel.')">
                @if ($canManage && ! $search)<a href="{{ route('app.products.create') }}" wire:navigate class="btn btn-primary">{{ __('Add product') }}</a>@endif
            </x-empty>
        @else
            <div class="overflow-x-auto">
                <table class="table">
                    <thead><tr>
                        <th class="w-14"><span class="sr-only">{{ __('Image') }}</span></th><th>{{ __('Product') }}</th>
                        <th class="hidden md:table-cell">{{ __('Category') }}</th><th class="text-right">{{ __('Price') }}</th>
                        <th class="text-right hidden sm:table-cell">{{ __('Cost') }}</th><th class="text-right">{{ __('Stock') }}</th><th><span class="sr-only">{{ __('Actions') }}</span></th>
                    </tr></thead>
                    <tbody>
                    @foreach ($products as $p)
                        @php($v = $p->defaultVariant)
                        <tr wire:key="p-{{ $p->id }}">
                            <td>
                                @if ($p->imageUrl())
                                    <img src="{{ $p->imageUrl() }}" alt="" loading="lazy" class="h-10 w-10 rounded-lg object-cover bg-mist">
                                @else
                                    <span class="grid place-items-center h-10 w-10 rounded-lg bg-mist text-gray">{{ icon_svg('image', 'h-4 w-4') }}</span>
                                @endif
                            </td>
                            <td>
                                <p class="font-medium">{{ $p->name_en }}</p>
                                <p class="text-[13px] text-muted">{{ $p->name_km }}
                                    @if ($v?->sku)<span class="tabular-nums">· {{ $v->sku }}</span>@endif
                                    @if (! $p->is_available)<span class="badge !h-5 ml-1">{{ __('Unavailable') }}</span>@endif
                                </p>
                            </td>
                            <td class="hidden md:table-cell text-muted">{{ $p->category ? loc($p->category) : '—' }}</td>
                            <td class="text-right tabular-nums font-medium">{{ $v ? money($v->price_minor) : '—' }}</td>
                            <td class="text-right tabular-nums text-muted hidden sm:table-cell">{{ $v && $v->cost_minor ? money($v->cost_minor) : '—' }}</td>
                            <td class="text-right tabular-nums">
                                @if ($p->track_stock && $p->type === 'goods')
                                    <span class="inline-flex items-center gap-1.5">
                                        @if ($v?->low_stock_threshold !== null && (int) $p->stock <= $v->low_stock_threshold)<span class="dot bg-caution" title="{{ __('Low stock') }}"></span>@endif
                                        {{ (int) $p->stock }}
                                    </span>
                                @else
                                    <span class="text-muted">—</span>
                                @endif
                            </td>
                            <td class="text-right whitespace-nowrap">
                                @if ($canManage)
                                    <div x-data="{ open: false }" class="relative inline-block">
                                        <button type="button" class="btn btn-ghost btn-icon btn-sm" @click="open = !open" @click.outside="open = false" aria-label="{{ __('Actions for :name', ['name' => $p->name_en]) }}">{{ icon_svg('chevron-down', 'h-4 w-4') }}</button>
                                        <div x-show="open" x-cloak x-transition.origin.top.right.duration.150ms class="pop absolute right-0 mt-1 w-44 p-1.5 z-20 text-left">
                                            @if (! $p->isArchived())
                                                <a href="{{ route('app.products.edit', $p) }}" wire:navigate class="flex items-center gap-2 px-3 py-2 rounded-lg hover:bg-mist text-sm">{{ icon_svg('pencil', 'h-4 w-4') }} {{ __('Edit') }}</a>
                                                <button wire:click="archive({{ $p->id }})" class="w-full flex items-center gap-2 px-3 py-2 rounded-lg hover:bg-mist text-sm">{{ icon_svg('archive', 'h-4 w-4') }} {{ __('Archive') }}</button>
                                            @else
                                                <button wire:click="restore({{ $p->id }})" class="w-full flex items-center gap-2 px-3 py-2 rounded-lg hover:bg-mist text-sm">{{ icon_svg('rotate-ccw', 'h-4 w-4') }} {{ __('Restore') }}</button>
                                            @endif
                                            <button wire:click="delete({{ $p->id }})" wire:confirm="{{ __('Delete this product permanently? Products with sales history can only be archived.') }}"
                                                    class="w-full flex items-center gap-2 px-3 py-2 rounded-lg hover:bg-mist text-sm text-negative">{{ icon_svg('trash-2', 'h-4 w-4') }} {{ __('Delete') }}</button>
                                        </div>
                                    </div>
                                @endif
                            </td>
                        </tr>
                    @endforeach
                    </tbody>
                </table>
            </div>
            <div class="px-4 py-3 border-t border-line">{{ $products->links() }}</div>
        @endif
    </div>

    <x-modal wire:model="showImport" :title="__('Import products')">
        <p class="text-[15px] text-muted">{{ __('Upload a CSV file (save as “CSV UTF-8” in Excel). Columns: name_en, name_km, category, sku, barcode, price, cost, stock, low_stock_threshold, show_on_menu. Rows with an existing SKU are updated.') }}</p>
        <form wire:submit="import" class="mt-4 space-y-4">
            <x-field error="csv"><input type="file" wire:model="csv" accept=".csv,text/csv" class="block w-full text-sm"></x-field>
            <div wire:loading wire:target="csv" class="text-sm text-muted">{{ __('Uploading…') }}</div>
            @if ($importResult)
                <div class="rounded-[var(--radius-md)] bg-mist p-3 text-sm">
                    <p class="font-medium">{{ __(':c created, :u updated.', ['c' => $importResult['created'], 'u' => $importResult['updated']]) }}</p>
                    @foreach (array_slice($importResult['errors'], 0, 8) as $err)<p class="text-negative mt-1">{{ $err }}</p>@endforeach
                </div>
            @endif
            <div class="flex justify-end gap-2">
                <button type="button" class="btn btn-secondary" wire:click="$set('showImport', false)">{{ __('Close') }}</button>
                <button class="btn btn-primary" wire:loading.attr="disabled">{{ __('Import') }}</button>
            </div>
        </form>
    </x-modal>
</div>
