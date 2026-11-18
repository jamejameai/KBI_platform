<div>
    <a href="{{ route('app.products') }}" wire:navigate class="inline-flex items-center gap-1 text-sm font-medium text-muted hover:text-ink mb-3">{{ icon_svg('arrow-left', 'h-4 w-4') }} {{ __('Products') }}</a>
    <x-page-header :title="$productId ? __('Edit product') : __('New product')" />

    <form wire:submit="save" class="grid lg:grid-cols-3 gap-4 items-start">
        <div class="lg:col-span-2 space-y-4">
            <section class="card card-pad space-y-4">
                <div class="grid sm:grid-cols-2 gap-4">
                    <x-field :label="__('Name (English)')" for="name_en" error="name_en"><input id="name_en" wire:model="name_en" class="input" required></x-field>
                    <x-field :label="__('Name (Khmer)')" for="name_km" error="name_km"><input id="name_km" wire:model="name_km" class="input" lang="km"></x-field>
                </div>
                <div class="grid sm:grid-cols-2 gap-4">
                    <x-field :label="__('Description (English)')" for="d_en" error="description_en"><textarea id="d_en" wire:model="description_en" class="input" rows="3"></textarea></x-field>
                    <x-field :label="__('Description (Khmer)')" for="d_km" error="description_km"><textarea id="d_km" wire:model="description_km" class="input" rows="3" lang="km"></textarea></x-field>
                </div>
            </section>

            <section class="card card-pad">
                <div class="flex items-center justify-between">
                    <h2 class="section-title">{{ count($variants) > 1 ? __('Options & prices') : __('Price & stock') }}</h2>
                    @if ($variantsEnabled)
                        <button type="button" wire:click="addVariant" class="btn btn-secondary btn-sm">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('Add option') }}</button>
                    @endif
                </div>
                <div class="mt-4 space-y-4">
                    @foreach ($variants as $i => $v)
                        <div wire:key="v-{{ $i }}-{{ $v['id'] ?? 'new' }}" class="{{ count($variants) > 1 ? 'rounded-[var(--radius-md)] ring-1 ring-inset ring-line p-4' : '' }} space-y-4">
                            @if (count($variants) > 1)
                                <div class="flex items-end gap-3">
                                    <x-field class="flex-1" :label="__('Option name (e.g. Large / Red)')" for="vn{{ $i }}" error="variants.{{ $i }}.name_en"><input id="vn{{ $i }}" wire:model="variants.{{ $i }}.name_en" class="input"></x-field>
                                    <x-field class="flex-1" :label="__('Khmer')" for="vk{{ $i }}"><input id="vk{{ $i }}" wire:model="variants.{{ $i }}.name_km" class="input" lang="km"></x-field>
                                    <button type="button" wire:click="removeVariant({{ $i }})" class="btn btn-ghost btn-icon" aria-label="{{ __('Remove option') }}">{{ icon_svg('trash-2', 'h-4 w-4') }}</button>
                                </div>
                            @endif
                            <div class="grid grid-cols-2 sm:grid-cols-4 gap-4">
                                <x-field :label="__('Selling price').' ('.$symbol.')'" for="vp{{ $i }}" error="variants.{{ $i }}.price">
                                    <input id="vp{{ $i }}" wire:model="variants.{{ $i }}.price" class="input tabular-nums" inputmode="decimal" required>
                                </x-field>
                                <x-field :label="__('Cost price').' ('.$symbol.')'" for="vc{{ $i }}" error="variants.{{ $i }}.cost">
                                    <input id="vc{{ $i }}" wire:model="variants.{{ $i }}.cost" class="input tabular-nums" inputmode="decimal">
                                </x-field>
                                <x-field :label="__('SKU')" for="vs{{ $i }}" error="variants.{{ $i }}.sku"><input id="vs{{ $i }}" wire:model="variants.{{ $i }}.sku" class="input"></x-field>
                                <x-field :label="__('Barcode')" for="vb{{ $i }}" error="variants.{{ $i }}.barcode"><input id="vb{{ $i }}" wire:model="variants.{{ $i }}.barcode" class="input" inputmode="numeric"></x-field>
                            </div>
                            @if ($track_stock && $type === 'goods')
                                <div class="grid grid-cols-2 sm:grid-cols-4 gap-4">
                                    <x-field :label="__('Low-stock alert at')" for="vl{{ $i }}" error="variants.{{ $i }}.low_stock_threshold">
                                        <input id="vl{{ $i }}" type="number" min="0" wire:model="variants.{{ $i }}.low_stock_threshold" class="input tabular-nums">
                                    </x-field>
                                    @if (! ($v['id'] ?? null))
                                        <x-field :label="__('Opening stock')" for="vo{{ $i }}" error="variants.{{ $i }}.initial_stock">
                                            <input id="vo{{ $i }}" type="number" min="0" wire:model="variants.{{ $i }}.initial_stock" class="input tabular-nums">
                                        </x-field>
                                    @endif
                                </div>
                            @endif
                        </div>
                    @endforeach
                </div>
                @if ($productId)<p class="hint mt-4">{{ __('Changing a price only affects new sales. Past orders keep the price they were sold at. Adjust stock in Inventory.') }}</p>@endif
            </section>

            @if ($groups->isNotEmpty())
                <section class="card card-pad">
                    <h2 class="section-title">{{ __('Options customers can choose') }}</h2>
                    <p class="hint !mt-1">{{ __('Size, sugar, ice, add-ons… Manage groups in Digital menu.') }}</p>
                    <div class="mt-3 flex flex-wrap gap-2">
                        @foreach ($groups as $g)
                            <label class="inline-flex items-center gap-2 h-9 px-3 rounded-full ring-1 ring-inset ring-line cursor-pointer has-[:checked]:bg-sage has-[:checked]:ring-leaf transition-colors">
                                <input type="checkbox" value="{{ $g->id }}" wire:model="modifier_group_ids" class="sr-only">
                                <span class="text-sm font-medium">{{ loc($g) }}</span>
                            </label>
                        @endforeach
                    </div>
                </section>
            @endif
        </div>

        <div class="space-y-4">
            <section class="card card-pad">
                <h2 class="section-title mb-3">{{ __('Photo') }}</h2>
                <label class="block aspect-square rounded-[var(--radius-md)] bg-mist overflow-hidden cursor-pointer relative group">
                    @if ($image)
                        <img src="{{ $image->temporaryUrl() }}" alt="" class="h-full w-full object-cover">
                    @elseif ($imageUrl)
                        <img src="{{ $imageUrl }}" alt="" class="h-full w-full object-cover">
                    @else
                        <span class="absolute inset-0 grid place-items-center text-muted text-sm text-center px-6">{{ icon_svg('upload', 'h-5 w-5 mx-auto mb-2') }}{{ __('Upload a photo (JPG, PNG or WebP)') }}</span>
                    @endif
                    <input type="file" wire:model="image" accept="image/jpeg,image/png,image/webp" class="sr-only">
                    <span wire:loading wire:target="image" class="absolute inset-0 skeleton"></span>
                </label>
                @error('image')<p class="error">{{ $message }}</p>@enderror
            </section>

            <section class="card card-pad space-y-4">
                <x-field :label="__('Category')" for="cat" error="product_category_id">
                    <select id="cat" wire:model="product_category_id" class="input">
                        <option value="">{{ __('None') }}</option>
                        @foreach ($categories as $c)<option value="{{ $c->id }}">{{ loc($c) }}</option>@endforeach
                    </select>
                </x-field>
                <div class="flex gap-2">
                    <input wire:model="newCategory" class="input h-9 text-sm" placeholder="{{ __('New category') }}" aria-label="{{ __('New category') }}">
                    <button type="button" wire:click="addCategory" class="btn btn-secondary btn-sm h-9">{{ __('Add') }}</button>
                </div>
                <x-field :label="__('Type')" for="type">
                    <select id="type" wire:model.live="type" class="input"><option value="goods">{{ __('Product / goods') }}</option><option value="service">{{ __('Service') }}</option></select>
                </x-field>
                @if ($type === 'service')
                    <x-field :label="__('Duration (minutes)')" for="dur" error="duration_minutes"><input id="dur" type="number" wire:model="duration_minutes" class="input"></x-field>
                @endif
                <div class="divide-hair">
                    <label class="flex items-center justify-between py-3 cursor-pointer"><span class="text-[15px]">{{ __('Available for sale') }}</span><input type="checkbox" wire:model="is_available" class="checkbox"></label>
                    <label class="flex items-center justify-between py-3 cursor-pointer"><span class="text-[15px]">{{ __('Show on digital menu') }}</span><input type="checkbox" wire:model="show_on_menu" class="checkbox"></label>
                    @if ($type === 'goods')
                        <label class="flex items-center justify-between py-3 cursor-pointer"><span class="text-[15px]">{{ __('Track stock') }}</span><input type="checkbox" wire:model.live="track_stock" class="checkbox"></label>
                    @endif
                </div>
            </section>

            <div class="flex gap-2">
                <a href="{{ route('app.products') }}" wire:navigate class="btn btn-secondary flex-1">{{ __('Cancel') }}</a>
                <button type="submit" class="btn btn-primary flex-1" wire:loading.attr="disabled" wire:target="save">
                    <span wire:loading.remove wire:target="save">{{ __('Save') }}</span>
                    <span wire:loading wire:target="save">{{ __('Saving…') }}</span>
                </button>
            </div>
        </div>
    </form>
</div>
