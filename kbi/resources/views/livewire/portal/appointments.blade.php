<div>
    <x-page-header :title="__('Appointments')" :subtitle="local_time($day, 'l, j F Y')">
        <x-slot:actions>
            <button wire:click="shift(-1)" class="btn btn-secondary btn-icon" aria-label="{{ __('Previous day') }}">{{ icon_svg('chevron-left', 'h-4 w-4') }}</button>
            <input type="date" wire:model.live="day" class="input !h-10 w-auto" aria-label="{{ __('Date') }}">
            <button wire:click="shift(1)" class="btn btn-secondary btn-icon" aria-label="{{ __('Next day') }}">{{ icon_svg('chevron-right', 'h-4 w-4') }}</button>
            <button wire:click="$set('showForm', true)" class="btn btn-primary">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('Book') }}</button>
        </x-slot:actions>
    </x-page-header>
    <div class="card overflow-hidden">
        @forelse ($items as $a)
            <div class="px-5 py-4 flex flex-wrap items-center gap-4 {{ $loop->first ? '' : 'border-t border-line' }} {{ in_array($a->status, ['cancelled', 'no_show'], true) ? 'opacity-50' : '' }}">
                <div class="w-24 tabular-nums"><p class="font-semibold">{{ local_time($a->starts_at, 'H:i') }}</p><p class="text-[13px] text-muted">{{ $a->duration_minutes }} {{ __('min') }}</p></div>
                <div class="flex-1 min-w-[160px]"><p class="font-medium">{{ $a->customer_name }}</p>
                    <p class="text-[13px] text-muted">{{ collect([$a->service ? loc($a->service) : null, $a->staff?->user?->name, $a->customer_phone])->filter()->implode(' · ') }}</p></div>
                <span class="badge {{ $a->status === 'completed' ? 'badge-positive' : '' }}">{{ __('appointment_status.'.$a->status) }}</span>
                @if ($a->status === 'booked')
                    <div class="flex gap-1"><button wire:click="setStatus({{ $a->id }}, 'completed')" class="btn btn-secondary btn-sm">{{ __('Done') }}</button>
                        <button wire:click="setStatus({{ $a->id }}, 'no_show')" class="btn btn-ghost btn-sm">{{ __('No-show') }}</button>
                        <button wire:click="setStatus({{ $a->id }}, 'cancelled')" class="btn btn-ghost btn-sm">{{ __('Cancel') }}</button></div>
                @endif
            </div>
        @empty
            <x-empty icon="calendar" :title="__('No appointments this day')" />
        @endforelse
    </div>
    <p class="hint">{{ __('Charge for completed services from the point of sale.') }}</p>

    <x-modal wire:model="showForm" :title="__('Book appointment')">
        <form wire:submit="save" class="space-y-4">
            <div class="grid grid-cols-2 gap-3">
                <x-field :label="__('Customer')" for="an" error="form.customer_name"><input id="an" wire:model="form.customer_name" class="input"></x-field>
                <x-field :label="__('Phone')" for="ap"><input id="ap" wire:model="form.customer_phone" class="input" type="tel"></x-field>
            </div>
            <div class="grid grid-cols-2 gap-3">
                <x-field :label="__('Service')" for="as"><select id="as" wire:model="form.product_id" class="input"><option value="">—</option>@foreach ($services as $s)<option value="{{ $s->id }}">{{ loc($s) }}</option>@endforeach</select></x-field>
                <x-field :label="__('Staff')" for="am"><select id="am" wire:model="form.membership_id" class="input"><option value="">—</option>@foreach ($staff as $m)<option value="{{ $m->id }}">{{ $m->user->name }}</option>@endforeach</select></x-field>
            </div>
            <div class="grid grid-cols-3 gap-3">
                <x-field :label="__('Date')" for="ad" error="form.date"><input id="ad" type="date" wire:model="form.date" class="input"></x-field>
                <x-field :label="__('Time')" for="at" error="form.time"><input id="at" type="time" wire:model="form.time" class="input"></x-field>
                <x-field :label="__('Minutes')" for="adu" error="form.duration_minutes"><input id="adu" type="number" wire:model="form.duration_minutes" class="input"></x-field>
            </div>
            <x-field :label="__('Note')" for="ano"><input id="ano" wire:model="form.note" class="input"></x-field>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('showForm', false)">{{ __('Cancel') }}</button><button class="btn btn-primary">{{ __('Book') }}</button></div>
        </form>
    </x-modal>
</div>
