<div>
    <a href="{{ route('app.customers') }}" wire:navigate class="inline-flex items-center gap-1 text-sm font-medium text-muted hover:text-ink mb-3">{{ icon_svg('arrow-left', 'h-4 w-4') }} {{ __('Customers') }}</a>
    <x-page-header :title="$c->name" :subtitle="collect([$c->phone, $c->email])->filter()->implode(' · ') ?: null">
        <x-slot:actions>
            @if ($c->phone)<a href="tel:{{ $c->phone }}" class="btn btn-secondary">{{ icon_svg('phone', 'h-4 w-4') }} {{ __('Call') }}</a>@endif
            @if ($this->can('customers.manage'))<button wire:click="$toggle('editing')" class="btn btn-secondary">{{ icon_svg('pencil', 'h-4 w-4') }} {{ __('Edit') }}</button>@endif
            @if ($this->can('debts.manage'))<a href="{{ route('app.debts') }}" wire:navigate class="btn btn-primary">{{ __('Debt book') }}</a>@endif
        </x-slot:actions>
    </x-page-header>

    <div class="grid grid-cols-3 gap-3 mb-4 max-w-2xl">
        <x-stat :label="__('Total spent')" :value="money($spent)" />
        <x-stat :label="__('Owes')" :value="money($owed)" :tone="$owed > 0 ? 'negative' : null" />
        <x-stat :label="__('Orders')" :value="$orders->count()" />
    </div>

    @if ($editing)
        <form wire:submit="save" class="card card-pad space-y-4 mb-4 max-w-2xl">
            <x-field :label="__('Name')" for="n" error="form.name"><input id="n" wire:model="form.name" class="input"></x-field>
            <div class="grid grid-cols-2 gap-3">
                <x-field :label="__('Phone')" for="p" error="form.phone"><input id="p" wire:model="form.phone" class="input"></x-field>
                <x-field :label="__('Email')" for="e" error="form.email"><input id="e" wire:model="form.email" class="input"></x-field>
            </div>
            <x-field :label="__('Address')" for="a"><input id="a" wire:model="form.address" class="input"></x-field>
            <x-field :label="__('Note')" for="no"><textarea id="no" wire:model="form.note" class="input"></textarea></x-field>
            <div class="flex justify-between gap-2">
                <button type="button" wire:click="archive" wire:confirm="{{ __('Archive this customer? Their orders and debts are kept.') }}" class="btn btn-danger">{{ __('Archive') }}</button>
                <button class="btn btn-primary">{{ __('Save') }}</button>
            </div>
        </form>
    @elseif ($c->note)
        <p class="card card-pad mb-4 text-[15px] max-w-2xl">{{ $c->note }}</p>
    @endif

    <div class="grid lg:grid-cols-2 gap-4 items-start">
        <section class="card overflow-hidden">
            <h2 class="section-title px-5 pt-5">{{ __('Debts') }}</h2>
            @forelse ($debts as $d)
                <div class="px-5 py-3 flex justify-between text-[15px] {{ $loop->first ? 'mt-2' : 'border-t border-line' }}">
                    <span>{{ local_time($d->created_at, 'd M Y') }} · {{ $d->origin === 'sale' ? __('Sale') : __('Opening balance') }}
                        <span class="block text-[13px] {{ $d->status === 'paid' ? 'text-positive' : ($d->isOverdue() ? 'text-negative' : 'text-muted') }}">{{ $d->status === 'paid' ? __('Paid') : ($d->isOverdue() ? __('Overdue') : __('Open')) }}</span></span>
                    <span class="text-right tabular-nums">{{ money($d->remainingMinor()) }}<span class="block text-[13px] text-muted">{{ __('of :t', ['t' => money($d->amount_minor)]) }}</span></span>
                </div>
            @empty
                <p class="px-5 py-5 text-[15px] text-muted">{{ __('No debts.') }}</p>
            @endforelse
            @if ($payments->isNotEmpty())
                <h3 class="px-5 pt-4 text-sm font-semibold border-t border-line">{{ __('Payment history') }}</h3>
                @foreach ($payments as $p)
                    <div class="px-5 py-2 flex justify-between text-sm"><span class="text-muted">{{ local_time($p->paid_at, 'd M Y') }} · {{ __(config('kbi.payment_methods.'.$p->method.'.label')) }}</span><span class="tabular-nums text-positive">+{{ money($p->amount_minor) }}</span></div>
                @endforeach
                <div class="pb-3"></div>
            @endif
        </section>
        <section class="card overflow-hidden">
            <h2 class="section-title px-5 pt-5">{{ __('Recent orders') }}</h2>
            @forelse ($orders as $o)
                <a href="{{ route('app.orders.show', $o) }}" wire:navigate class="px-5 py-3 flex justify-between items-center text-[15px] hover:bg-mist/60 {{ $loop->first ? 'mt-2' : 'border-t border-line' }}">
                    <span><span class="font-medium tabular-nums">{{ $o->displayNumber() }}</span> <span class="text-muted">· {{ local_time($o->created_at, 'd M Y') }}</span></span>
                    <span class="flex items-center gap-3"><x-order-status :status="$o->status" /><span class="tabular-nums">{{ money($o->total_minor, $o->currency) }}</span></span>
                </a>
            @empty
                <p class="px-5 py-5 text-[15px] text-muted">{{ __('No orders yet.') }}</p>
            @endforelse
        </section>
    </div>
</div>
