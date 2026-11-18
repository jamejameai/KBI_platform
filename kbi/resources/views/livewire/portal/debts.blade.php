<div>
    <x-page-header :title="__('Debt book')" :subtitle="__('Customers who bought on credit. Repayments are cash in, never a second sale.')">
        <x-slot:actions><button wire:click="$set('showNew', true)" class="btn btn-primary">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('Add debt') }}</button></x-slot:actions>
    </x-page-header>

    <div class="grid grid-cols-3 gap-3 mb-5 max-w-2xl">
        <x-stat :label="__('Outstanding')" :value="money($totals['outstanding'])" />
        <x-stat :label="__('Overdue')" :value="money($totals['overdue'])" :tone="$totals['overdue'] > 0 ? 'negative' : null" />
        <x-stat :label="__('Customers')" :value="$totals['customers']" />
    </div>

    <div class="segmented mb-4" role="tablist">
        @foreach (['open' => __('Open'), 'overdue' => __('Overdue'), 'paid' => __('Paid'), 'all' => __('All')] as $k => $label)
            <button type="button" role="tab" wire:click="$set('filter', '{{ $k }}')" aria-selected="{{ $filter === $k ? 'true' : 'false' }}">{{ $label }}</button>
        @endforeach
    </div>

    <div class="card overflow-hidden">
        @if ($debts->isEmpty())
            <x-empty icon="book-open" :title="__('No debts here')" />
        @else
            <ul class="divide-hair">
                @foreach ($debts as $d)
                    <li class="px-5 py-4 flex flex-wrap items-center gap-x-4 gap-y-2" wire:key="d-{{ $d->id }}">
                        <div class="flex-1 min-w-[180px]">
                            <a href="{{ route('app.customers.show', $d->customer_id) }}" wire:navigate class="font-medium hover:underline underline-offset-4">{{ $d->customer->name }}</a>
                            <p class="text-[13px] text-muted">
                                {{ $d->origin === 'sale' ? __('From a sale') : __('Opening balance') }}{{ $d->note ? ' · '.$d->note : '' }}
                                @if ($d->due_date)· <span class="{{ $d->isOverdue() ? 'text-negative font-medium' : '' }}">{{ $d->isOverdue() ? __('Overdue since :d', ['d' => $d->due_date->format('d M')]) : __('Due :d', ['d' => $d->due_date->format('d M')]) }}</span>@endif
                            </p>
                        </div>
                        <div class="text-right">
                            <p class="font-semibold tabular-nums">{{ money($d->remainingMinor()) }}</p>
                            @if ($d->paid_minor)<p class="text-[12.5px] text-muted tabular-nums">{{ __('of :t', ['t' => money($d->amount_minor)]) }}</p>@endif
                        </div>
                        @if ($d->status === 'open')
                            <div class="flex gap-1">
                                <button wire:click="$set('reminderId', {{ $d->id }})" class="btn btn-ghost btn-sm">{{ icon_svg('send', 'h-4 w-4') }} <span class="hidden sm:inline">{{ __('Remind') }}</span></button>
                                <button wire:click="startPay({{ $d->id }})" class="btn btn-secondary btn-sm">{{ __('Record payment') }}</button>
                            </div>
                        @else
                            <span class="badge badge-positive">{{ __('Paid') }}</span>
                        @endif
                    </li>
                @endforeach
            </ul>
        @endif
    </div>

    <x-modal wire:model="payDebtId" :title="__('Record debt payment')">
        <form wire:submit="pay" class="space-y-4">
            <div class="grid grid-cols-3 gap-3">
                <x-field class="col-span-2" :label="__('Amount')" for="da" error="payAmount"><input id="da" wire:model="payAmount" class="input tabular-nums text-lg" inputmode="decimal"></x-field>
                <x-field :label="__('Currency')" for="dc"><select id="dc" wire:model="payCurrency" class="input"><option>USD</option><option>KHR</option></select></x-field>
            </div>
            <x-field :label="__('Method')" for="dm"><select id="dm" wire:model="payMethod" class="input">
                @foreach (['cash', 'bank_transfer', 'khqr', 'aba_payway'] as $m)<option value="{{ $m }}">{{ __(config('kbi.payment_methods.'.$m.'.label')) }}</option>@endforeach</select></x-field>
            <p class="hint">{{ __('Partial payments are fine. The amount cannot exceed what is owed.') }}</p>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('payDebtId', null)">{{ __('Cancel') }}</button><button class="btn btn-primary">{{ __('Save payment') }}</button></div>
        </form>
    </x-modal>

    <x-modal wire:model="showNew" :title="__('Add debt')">
        <form wire:submit="createDebt" class="space-y-4">
            <p class="text-[15px] text-muted">{{ __('Use this for balances from before you used KBI. Sales on credit are added from the sale itself.') }}</p>
            <x-field :label="__('Customer')" for="nc" error="new.customer_id"><select id="nc" wire:model="new.customer_id" class="input"><option value="">{{ __('Choose…') }}</option>
                @foreach ($customers as $c)<option value="{{ $c->id }}">{{ $c->name }} {{ $c->phone }}</option>@endforeach</select></x-field>
            <div class="grid grid-cols-2 gap-3">
                <x-field :label="__('Amount')" for="na" error="new.amount"><input id="na" wire:model="new.amount" class="input tabular-nums" inputmode="decimal"></x-field>
                <x-field :label="__('Due date')" for="nd" error="new.due_date"><input id="nd" type="date" wire:model="new.due_date" class="input"></x-field>
            </div>
            <x-field :label="__('Note')" for="nn"><input id="nn" wire:model="new.note" class="input"></x-field>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('showNew', false)">{{ __('Cancel') }}</button><button class="btn btn-primary">{{ __('Add debt') }}</button></div>
        </form>
    </x-modal>

    <x-modal wire:model="reminderId" :title="__('Payment reminder')">
        @if ($reminder)
            <div class="space-y-4" x-data="{ copied: null }">
                @foreach (['km' => $reminderKm, 'en' => $reminderEn] as $lang => $text)
                    <div class="rounded-[var(--radius-md)] bg-mist p-4">
                        <p class="text-[15px]" lang="{{ $lang }}">{{ $text }}</p>
                        <div class="mt-3 flex gap-2">
                            <button type="button" class="btn btn-secondary btn-sm" @click="navigator.clipboard.writeText(@js($text)); copied = '{{ $lang }}'">
                                <span x-text="copied === '{{ $lang }}' ? @js(__('Copied')) : @js(__('Copy'))"></span></button>
                            <a href="https://t.me/share/url?url=&text={{ rawurlencode($text) }}" target="_blank" rel="noopener" class="btn btn-ghost btn-sm">{{ icon_svg('send', 'h-4 w-4') }} Telegram</a>
                            @if ($reminder->customer->phone)<a href="sms:{{ $reminder->customer->phone }}?body={{ rawurlencode($text) }}" class="btn btn-ghost btn-sm">SMS</a>@endif
                        </div>
                    </div>
                @endforeach
            </div>
        @endif
    </x-modal>
</div>
