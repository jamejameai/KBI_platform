<div>
    <x-page-header :title="__('Cash drawer')" :subtitle="__('Open the drawer each morning and count it at closing.')">
        <x-slot:actions>
            @if ($branches->count() > 1)
                <select wire:model.live="branchId" class="input !h-10 w-auto" aria-label="{{ __('Branch') }}">@foreach ($branches as $br)<option value="{{ $br->id }}">{{ $br->name }}</option>@endforeach</select>
            @endif
        </x-slot:actions>
    </x-page-header>

    <div class="grid lg:grid-cols-2 gap-4 items-start">
        <section class="card card-pad">
            @if ($open)
                <span class="badge badge-positive"><span class="dot bg-positive"></span>{{ __('Open since :t', ['t' => local_time($open->opened_at, 'H:i')]) }}</span>
                <dl class="mt-4 space-y-2 text-[15px]">
                    <div class="flex justify-between"><dt class="text-muted">{{ __('Opening cash') }}</dt><dd class="tabular-nums">{{ money($open->opening_float_minor) }}</dd></div>
                    <div class="flex justify-between text-lg font-semibold"><dt>{{ __('Expected in drawer') }}</dt><dd class="tabular-nums">{{ money($expected) }}</dd></div>
                </dl>
                <p class="hint">{{ __('Opening cash + cash sales + cash debt payments − cash refunds − expenses paid from the drawer.') }}</p>
                <form wire:submit="close" class="mt-5 space-y-3 border-t border-line pt-5">
                    <x-field :label="__('Counted cash')" for="cnt" error="counted"><input id="cnt" wire:model="counted" class="input tabular-nums text-lg" inputmode="decimal"></x-field>
                    <x-field :label="__('Note')" for="cn"><input id="cn" wire:model="note" class="input"></x-field>
                    <button class="btn btn-primary w-full" wire:confirm="{{ __('Close the cash drawer for today?') }}">{{ __('Close drawer') }}</button>
                </form>
            @else
                <h2 class="section-title">{{ __('Drawer is closed') }}</h2>
                <form wire:submit="open" class="mt-4 space-y-3">
                    <x-field :label="__('Opening cash (float)')" for="fl" error="float"><input id="fl" wire:model="float" class="input tabular-nums text-lg" inputmode="decimal" placeholder="0"></x-field>
                    <button class="btn btn-primary w-full">{{ __('Open drawer') }}</button>
                </form>
            @endif
        </section>

        <section class="card overflow-hidden">
            <h2 class="section-title px-5 pt-5">{{ __('Closing history') }}</h2>
            @if ($history->isEmpty())
                <p class="px-5 py-6 text-[15px] text-muted">{{ __('No closed sessions yet.') }}</p>
            @else
                <ul class="mt-2 divide-hair">
                    @foreach ($history as $h)
                        <li class="px-5 py-3 flex items-center justify-between gap-4 text-[15px]">
                            <div><p class="font-medium">{{ local_time($h->closed_at, 'd M Y') }}</p><p class="text-[13px] text-muted">{{ $h->closer?->name }} · {{ __('expected') }} {{ money($h->expected_cash_minor) }}</p></div>
                            <div class="text-right"><p class="tabular-nums">{{ money($h->counted_cash_minor) }}</p>
                                <p class="text-[13px] tabular-nums {{ $h->difference_minor === 0 ? 'text-muted' : ($h->difference_minor > 0 ? 'text-positive' : 'text-negative') }}">{{ $h->difference_minor === 0 ? __('Balanced') : ($h->difference_minor > 0 ? '+' : '').money($h->difference_minor) }}</p></div>
                        </li>
                    @endforeach
                </ul>
            @endif
        </section>
    </div>
</div>
