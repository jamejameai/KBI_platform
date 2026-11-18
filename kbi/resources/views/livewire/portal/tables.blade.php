<div>
    <x-page-header :title="__('Tables')" :subtitle="__('Each table has its own QR code. Orders arrive tagged with the table.')">
        <x-slot:actions>
            @if ($tables->isNotEmpty())<a href="{{ route('app.tables.print') }}" target="_blank" class="btn btn-secondary">{{ icon_svg('printer', 'h-4 w-4') }} {{ __('Print QR codes') }}</a>@endif
            <button wire:click="edit" class="btn btn-primary">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('Add table') }}</button>
        </x-slot:actions>
    </x-page-header>
    @unless ($b->menu_published && $b->qr_ordering_enabled)
        <p class="mb-4 text-[15px] flex items-center gap-2"><span class="dot bg-caution"></span>{{ __('QR ordering is not live yet.') }} <a href="{{ route('app.menu', ['tab' => 'publish']) }}" wire:navigate class="font-medium underline underline-offset-4">{{ __('Publish your menu') }}</a></p>
    @endunless
    <div class="grid sm:grid-cols-2 lg:grid-cols-3 gap-3">
        @forelse ($tables as $t)
            <div class="card card-pad flex gap-4 {{ $t->is_active ? '' : 'opacity-60' }}" wire:key="t-{{ $t->id }}">
                <img src="{{ route('app.tables.qr', $t) }}" alt="{{ __('QR code for table :t', ['t' => $t->name]) }}" class="h-24 w-24 rounded-lg ring-1 ring-line bg-white p-1" loading="lazy">
                <div class="min-w-0 flex-1">
                    <p class="text-lg font-semibold">{{ $t->name }}</p>
                    <p class="text-[13px] text-muted">{{ collect([$t->seats ? trans_choice(':n seat|:n seats', $t->seats, ['n' => $t->seats]) : null, $t->branch?->name])->filter()->implode(' · ') }}</p>
                    <div class="mt-2 flex flex-wrap gap-1">
                        <button wire:click="edit({{ $t->id }})" class="btn btn-ghost btn-sm">{{ __('Edit') }}</button>
                        <button wire:click="toggle({{ $t->id }})" class="btn btn-ghost btn-sm">{{ $t->is_active ? __('Disable') : __('Enable') }}</button>
                        <button wire:click="rotate({{ $t->id }})" wire:confirm="{{ __('Create a new QR code? The old printed code will stop working.') }}" class="btn btn-ghost btn-sm">{{ __('New QR') }}</button>
                        <button wire:click="delete({{ $t->id }})" wire:confirm="{{ __('Remove this table?') }}" class="btn btn-ghost btn-sm text-negative">{{ __('Remove') }}</button>
                    </div>
                </div>
            </div>
        @empty
            <div class="card sm:col-span-2 lg:col-span-3"><x-empty icon="utensils" :title="__('No tables yet')" :text="__('Add your tables to generate a unique QR code for each one.')" /></div>
        @endforelse
    </div>

    <x-modal wire:model="editId" :title="__('Table')">
        <form wire:submit="save" class="space-y-4">
            <div class="grid grid-cols-2 gap-3">
                <x-field :label="__('Name or number')" for="tn" error="form.name"><input id="tn" wire:model="form.name" class="input" placeholder="T1"></x-field>
                <x-field :label="__('Seats')" for="ts" error="form.seats"><input id="ts" type="number" wire:model="form.seats" class="input"></x-field>
            </div>
            @if ($branches->count() > 1)
                <x-field :label="__('Branch')" for="tb"><select id="tb" wire:model="form.branch_id" class="input"><option value="">{{ __('Main') }}</option>@foreach ($branches as $br)<option value="{{ $br->id }}">{{ $br->name }}</option>@endforeach</select></x-field>
            @endif
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('editId', null)">{{ __('Cancel') }}</button><button class="btn btn-primary">{{ __('Save') }}</button></div>
        </form>
    </x-modal>
</div>
