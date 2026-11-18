<div>
    <x-page-header :title="__('Customers')" :subtitle="__('Purchase history, balances and notes for each customer.')">
        <x-slot:actions>@if ($canManage)<button wire:click="$set('showForm', true)" class="btn btn-primary">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('Add customer') }}</button>@endif</x-slot:actions>
    </x-page-header>
    <label class="relative block mb-4 max-w-md">
        <span class="sr-only">{{ __('Search customers') }}</span>
        <span class="absolute left-3.5 top-1/2 -translate-y-1/2 text-muted">{{ icon_svg('search', 'h-4 w-4') }}</span>
        <input type="search" wire:model.live.debounce.300ms="search" class="input pl-10" placeholder="{{ __('Name or phone') }}">
    </label>
    <div class="card overflow-hidden">
        @if ($customers->isEmpty())
            <x-empty icon="users" :title="__('No customers yet')" :text="__('Customers are added here, from a sale, or automatically from online orders.')" />
        @else
            <ul class="divide-hair">
                @foreach ($customers as $c)
                    <li><a href="{{ route('app.customers.show', $c) }}" wire:navigate class="px-5 py-3.5 flex items-center gap-4 hover:bg-mist/60 transition-colors">
                        <span class="grid place-items-center h-10 w-10 rounded-full bg-mist font-semibold text-muted shrink-0">{{ mb_strtoupper(mb_substr($c->name, 0, 1)) }}</span>
                        <span class="flex-1 min-w-0"><span class="block font-medium truncate">{{ $c->name }}</span>
                            <span class="block text-[13px] text-muted">{{ $c->phone ?: '—' }} · {{ trans_choice(':n order|:n orders', $c->orders_count, ['n' => $c->orders_count]) }}</span></span>
                        @if ((int) $c->owed > 0)<span class="text-right"><span class="block text-[12.5px] text-muted">{{ __('Owes') }}</span><span class="font-semibold tabular-nums">{{ money((int) $c->owed) }}</span></span>@endif
                        {{ icon_svg('chevron-right', 'h-4 w-4 text-muted') }}
                    </a></li>
                @endforeach
            </ul>
            <div class="px-4 py-3 border-t border-line">{{ $customers->links() }}</div>
        @endif
    </div>

    <x-modal wire:model="showForm" :title="__('Add customer')">
        <form wire:submit="save" class="space-y-4">
            <x-field :label="__('Name')" for="cn" error="form.name"><input id="cn" wire:model="form.name" class="input" autofocus></x-field>
            <div class="grid grid-cols-2 gap-3">
                <x-field :label="__('Phone')" for="cp" error="form.phone"><input id="cp" wire:model="form.phone" class="input" type="tel"></x-field>
                <x-field :label="__('Email')" for="ce" error="form.email"><input id="ce" wire:model="form.email" class="input" type="email"></x-field>
            </div>
            <x-field :label="__('Address')" for="ca"><input id="ca" wire:model="form.address" class="input"></x-field>
            <x-field :label="__('Note')" for="cno"><textarea id="cno" wire:model="form.note" class="input"></textarea></x-field>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('showForm', false)">{{ __('Cancel') }}</button><button class="btn btn-primary">{{ __('Save') }}</button></div>
        </form>
    </x-modal>
</div>
