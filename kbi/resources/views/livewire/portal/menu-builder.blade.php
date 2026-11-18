<div>
    <x-page-header :title="__('Digital menu')" :subtitle="__('What customers see when they scan your QR code or open your online store.')">
        <x-slot:actions>
            <span class="badge {{ $b->menu_published ? 'badge-positive' : '' }}"><span class="dot {{ $b->menu_published ? 'bg-positive' : 'bg-gray' }}"></span>{{ $b->menu_published ? __('Published') : __('Not published') }}</span>
            <a href="{{ route('menu.show', $b->slug) }}" target="_blank" rel="noopener" class="btn btn-secondary">{{ icon_svg('eye', 'h-4 w-4') }} {{ __('Preview') }}</a>
        </x-slot:actions>
    </x-page-header>

    <div class="segmented mb-5" role="tablist">
        @foreach (['items' => __('Items'), 'categories' => __('Categories'), 'options' => __('Options'), 'publish' => __('Publish')] as $k => $label)
            <button type="button" role="tab" wire:click="$set('tab', '{{ $k }}')" aria-selected="{{ $tab === $k ? 'true' : 'false' }}">{{ $label }}</button>
        @endforeach
    </div>

    @if ($tab === 'items')
        <div class="card overflow-hidden">
            @if ($products->isEmpty())
                <x-empty icon="utensils" :title="__('No products yet')"><a href="{{ route('app.products.create') }}" wire:navigate class="btn btn-primary">{{ __('Add product') }}</a></x-empty>
            @else
                <div class="overflow-x-auto"><table class="table">
                    <thead><tr><th>{{ __('Item') }}</th><th class="hidden sm:table-cell">{{ __('Category') }}</th><th class="text-right">{{ __('Price') }}</th><th class="text-center">{{ __('On menu') }}</th><th class="text-center">{{ __('Available') }}</th></tr></thead>
                    <tbody>
                    @foreach ($products as $p)
                        <tr wire:key="mi-{{ $p->id }}">
                            <td><a href="{{ route('app.products.edit', $p) }}" wire:navigate class="font-medium hover:underline underline-offset-4">{{ $p->name_en }}</a><span class="block text-[13px] text-muted">{{ $p->name_km }}</span></td>
                            <td class="hidden sm:table-cell text-muted">{{ $p->category ? loc($p->category) : '—' }}</td>
                            <td class="text-right tabular-nums">{{ money($p->defaultVariant?->price_minor ?? 0) }}</td>
                            <td class="text-center"><input type="checkbox" class="checkbox" @checked($p->show_on_menu) wire:click="toggleItem({{ $p->id }}, 'show_on_menu')" aria-label="{{ __('Show :n on menu', ['n' => $p->name_en]) }}"></td>
                            <td class="text-center"><input type="checkbox" class="checkbox" @checked($p->is_available) wire:click="toggleItem({{ $p->id }}, 'is_available')" aria-label="{{ __(':n available', ['n' => $p->name_en]) }}"></td>
                        </tr>
                    @endforeach
                    </tbody>
                </table></div>
            @endif
        </div>
        <p class="hint">{{ __('Turn “Available” off when something sells out — customers will see it as unavailable and cannot order it.') }}</p>
    @elseif ($tab === 'categories')
        <form wire:submit="addCategory" class="card card-pad flex flex-col sm:flex-row gap-3 mb-4 max-w-3xl">
            <x-field class="flex-1" error="catName"><input wire:model="catName" class="input" placeholder="{{ __('Category name (English)') }}" aria-label="{{ __('Category name (English)') }}"></x-field>
            <input wire:model="catNameKm" class="input sm:flex-1" lang="km" placeholder="{{ __('Khmer name') }}" aria-label="{{ __('Khmer name') }}">
            <button class="btn btn-primary">{{ __('Add') }}</button>
        </form>
        <div class="card overflow-hidden max-w-3xl">
            @forelse ($categories as $c)
                <div class="px-5 py-3 flex items-center gap-3 {{ $loop->first ? '' : 'border-t border-line' }}" wire:key="mc-{{ $c->id }}">
                    <div class="flex flex-col">
                        <button wire:click="moveCategory({{ $c->id }}, -1)" class="text-muted hover:text-ink" aria-label="{{ __('Move up') }}">{{ icon_svg('chevron-down', 'h-4 w-4 rotate-180') }}</button>
                        <button wire:click="moveCategory({{ $c->id }}, 1)" class="text-muted hover:text-ink" aria-label="{{ __('Move down') }}">{{ icon_svg('chevron-down', 'h-4 w-4') }}</button>
                    </div>
                    <div class="flex-1"><p class="font-medium">{{ $c->name_en }}</p><p class="text-[13px] text-muted">{{ $c->name_km }} · {{ trans_choice(':n item|:n items', $c->products_count, ['n' => $c->products_count]) }}</p></div>
                    <label class="inline-flex items-center gap-2 text-sm"><input type="checkbox" class="checkbox" @checked($c->show_on_menu) wire:click="toggleCategory({{ $c->id }})"> {{ __('Visible') }}</label>
                    <button wire:click="deleteCategory({{ $c->id }})" wire:confirm="{{ __('Remove this category? Its products are kept.') }}" class="btn btn-ghost btn-icon btn-sm" aria-label="{{ __('Remove') }}">{{ icon_svg('trash-2', 'h-4 w-4') }}</button>
                </div>
            @empty
                <x-empty icon="layers" :title="__('No categories yet')" />
            @endforelse
        </div>
    @elseif ($tab === 'options')
        <button wire:click="editGroup" class="btn btn-primary mb-4">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('New option group') }}</button>
        <div class="grid sm:grid-cols-2 gap-3">
            @forelse ($groups as $g)
                <div class="card card-pad" wire:key="mg-{{ $g->id }}">
                    <div class="flex items-start justify-between gap-3">
                        <div><p class="font-semibold">{{ $g->name_en }} <span class="font-normal text-muted">{{ $g->name_km }}</span></p>
                            <p class="text-[13px] text-muted">{{ $g->min_select ? __('Required') : __('Optional') }} · {{ __('choose up to :n', ['n' => $g->max_select]) }} · {{ trans_choice('used by :n item|used by :n items', $g->products_count, ['n' => $g->products_count]) }}</p></div>
                        <div class="flex"><button wire:click="editGroup({{ $g->id }})" class="btn btn-ghost btn-icon btn-sm" aria-label="{{ __('Edit') }}">{{ icon_svg('pencil', 'h-4 w-4') }}</button>
                            <button wire:click="deleteGroup({{ $g->id }})" wire:confirm="{{ __('Delete this option group?') }}" class="btn btn-ghost btn-icon btn-sm" aria-label="{{ __('Delete') }}">{{ icon_svg('trash-2', 'h-4 w-4') }}</button></div>
                    </div>
                    <div class="mt-3 flex flex-wrap gap-1.5">
                        @foreach ($g->options as $o)<span class="badge {{ $o->is_available ? '' : 'line-through opacity-60' }}">{{ $o->name_en }}@if ($o->price_delta_minor) +{{ money($o->price_delta_minor) }}@endif</span>@endforeach
                    </div>
                </div>
            @empty
                <div class="card sm:col-span-2"><x-empty icon="layers" :title="__('No option groups yet')" :text="__('Create groups like Size (Small / Medium / Large), Sugar (0% / 50% / 100%) or Add-ons, then attach them to products.')" /></div>
            @endforelse
        </div>
    @elseif ($tab === 'publish')
        <div class="grid lg:grid-cols-2 gap-4 items-start">
            <form wire:submit="saveChannels" class="card card-pad">
                <h2 class="section-title">{{ __('Ordering channels') }}</h2>
                <div class="mt-3 divide-hair">
                    @foreach ([
                        'menu_published' => [__('Publish menu'), __('Customers can open your menu.')],
                        'qr_ordering_enabled' => [__('QR table ordering'), __('Customers order from their table.')],
                        'takeaway_enabled' => [__('Takeaway'), __('Order from the general menu QR without a table.')],
                        'online_ordering_enabled' => [__('Online store'), $onlineAllowed ? __('Customers order from your store link.') : __('Not included in your plan.')],
                        'pickup_enabled' => [__('Pickup'), __('Online orders collected at the shop.')],
                        'delivery_enabled' => [__('Delivery'), __('Online orders with a delivery address.')],
                        'order_tracking_enabled' => [__('Order tracking'), __('Customers can follow their order status.')],
                    ] as $key => [$label, $hint])
                        <label class="flex items-center justify-between gap-4 py-3 cursor-pointer">
                            <span><span class="block text-[15px] font-medium">{{ $label }}</span><span class="block text-[13px] text-muted">{{ $hint }}</span></span>
                            <input type="checkbox" wire:model="channels.{{ $key }}" class="checkbox" @disabled($key === 'online_ordering_enabled' && ! $onlineAllowed)>
                        </label>
                    @endforeach
                </div>
                @error('channels.online_ordering_enabled')<p class="error">{{ $message }}</p>@enderror
                <button class="btn btn-primary w-full mt-4">{{ __('Save') }}</button>
            </form>
            <section class="card card-pad">
                <h2 class="section-title">{{ __('Your links') }}</h2>
                <div class="mt-4 flex gap-5 items-start">
                    <div class="w-36 shrink-0 rounded-[var(--radius-md)] bg-white ring-1 ring-line p-2 [&_svg]:w-full [&_svg]:h-auto" role="img" aria-label="{{ __('QR code for your menu') }}">{!! $qr !!}</div>
                    <div class="space-y-4 min-w-0 text-[15px]" x-data="{ copied: '' }">
                        <div><p class="text-[13px] text-muted">{{ __('Menu (takeaway / general)') }}</p><p class="font-medium break-all">{{ $menuUrl }}</p>
                            <button type="button" class="text-sm underline underline-offset-4" @click="navigator.clipboard.writeText(@js($menuUrl)); copied = 'm'" x-text="copied === 'm' ? @js(__('Copied')) : @js(__('Copy link'))"></button></div>
                        <div><p class="text-[13px] text-muted">{{ __('Online store') }}</p><p class="font-medium break-all">{{ $storeUrl }}</p>
                            <button type="button" class="text-sm underline underline-offset-4" @click="navigator.clipboard.writeText(@js($storeUrl)); copied = 's'" x-text="copied === 's' ? @js(__('Copied')) : @js(__('Copy link'))"></button></div>
                        @if ($b->hasCapability('tables'))<a href="{{ route('app.tables') }}" wire:navigate class="btn btn-secondary btn-sm">{{ __('Table QR codes') }} →</a>@endif
                    </div>
                </div>
            </section>
        </div>
    @endif

    <x-modal wire:model="groupId" :title="__('Option group')">
        <form wire:submit="saveGroup" class="space-y-4">
            <div class="grid grid-cols-2 gap-3">
                <x-field :label="__('Name')" for="gn" error="group.name_en"><input id="gn" wire:model="group.name_en" class="input" placeholder="{{ __('e.g. Sugar') }}"></x-field>
                <x-field :label="__('Khmer')" for="gk"><input id="gk" wire:model="group.name_km" class="input" lang="km"></x-field>
            </div>
            <div class="grid grid-cols-2 gap-3">
                <x-field :label="__('Minimum choices')" for="gmin" error="group.min_select" :hint="__('0 = optional')"><input id="gmin" type="number" min="0" wire:model="group.min_select" class="input"></x-field>
                <x-field :label="__('Maximum choices')" for="gmax" error="group.max_select"><input id="gmax" type="number" min="1" wire:model="group.max_select" class="input"></x-field>
            </div>
            <div class="space-y-2">
                <p class="label">{{ __('Choices') }}</p>
                @foreach ($options as $i => $o)
                    <div class="grid grid-cols-[1fr_1fr_80px_auto] gap-2 items-start" wire:key="go-{{ $i }}">
                        <x-field error="options.{{ $i }}.name_en"><input wire:model="options.{{ $i }}.name_en" class="input h-10" placeholder="{{ __('Name') }}" aria-label="{{ __('Choice name') }}"></x-field>
                        <input wire:model="options.{{ $i }}.name_km" class="input h-10" lang="km" placeholder="{{ __('Khmer') }}" aria-label="{{ __('Khmer') }}">
                        <x-field error="options.{{ $i }}.price"><input wire:model="options.{{ $i }}.price" class="input h-10 tabular-nums" inputmode="decimal" aria-label="{{ __('Extra price') }}"></x-field>
                        <button type="button" wire:click="removeOption({{ $i }})" class="btn btn-ghost btn-icon" aria-label="{{ __('Remove') }}">{{ icon_svg('x', 'h-4 w-4') }}</button>
                        <label class="col-span-4 -mt-1 flex gap-4 text-[13px] text-muted">
                            <span class="inline-flex items-center gap-1.5"><input type="checkbox" wire:model="options.{{ $i }}.is_default" class="checkbox !h-4 !w-4"> {{ __('Default') }}</span>
                            <span class="inline-flex items-center gap-1.5"><input type="checkbox" wire:model="options.{{ $i }}.is_available" class="checkbox !h-4 !w-4"> {{ __('Available') }}</span>
                        </label>
                    </div>
                @endforeach
                <button type="button" wire:click="addOption" class="btn btn-secondary btn-sm">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('Add choice') }}</button>
            </div>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('groupId', null)">{{ __('Cancel') }}</button><button class="btn btn-primary">{{ __('Save') }}</button></div>
        </form>
    </x-modal>
</div>
