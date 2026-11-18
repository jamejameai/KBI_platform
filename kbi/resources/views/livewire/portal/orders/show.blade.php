<div>
    <a href="{{ route('app.orders') }}" wire:navigate class="inline-flex items-center gap-1 text-sm font-medium text-muted hover:text-ink mb-3">{{ icon_svg('arrow-left', 'h-4 w-4') }} {{ __('Orders') }}</a>
    <x-page-header :title="__('Order').' '.$o->displayNumber()"
                   :subtitle="__('order_channel.'.$o->channel).' · '.__('fulfillment.'.$o->fulfillment).($o->table ? ' · '.__('Table :t', ['t' => $o->table->name]) : '').' · '.local_time($o->created_at)">
        <x-slot:actions>
            <x-order-status :status="$o->status" />
            <a href="{{ route('app.orders.receipt', $o) }}" target="_blank" class="btn btn-secondary">{{ icon_svg('printer', 'h-4 w-4') }} {{ __('Receipt') }}</a>
        </x-slot:actions>
    </x-page-header>

    <div class="grid lg:grid-cols-3 gap-4 items-start">
        <div class="lg:col-span-2 space-y-4">
            <section class="card" aria-labelledby="items-title">
                <h2 id="items-title" class="section-title px-5 sm:px-6 pt-5">{{ __('Items') }}</h2>
                <ul class="mt-2 divide-hair">
                    @foreach ($o->items as $it)
                        <li class="px-5 sm:px-6 py-3.5 flex gap-4">
                            <span class="font-semibold tabular-nums w-8">{{ $it->quantity }}×</span>
                            <div class="flex-1 min-w-0">
                                <p class="font-medium">{{ $it->name() }} @if ($it->variant_name)<span class="text-muted font-normal">· {{ $it->variant_name }}</span>@endif</p>
                                @foreach ($it->modifiers as $m)
                                    <p class="text-[13px] text-muted">{{ $m->group_name }}: {{ $m->name() }}@if ($m->price_delta_minor) (+{{ money($m->price_delta_minor, $o->currency) }})@endif</p>
                                @endforeach
                                @if ($it->note)<p class="text-[13px] mt-0.5">“{{ $it->note }}”</p>@endif
                            </div>
                            <span class="tabular-nums font-medium">{{ money($it->line_total_minor, $o->currency) }}</span>
                        </li>
                    @endforeach
                </ul>
                <dl class="px-5 sm:px-6 py-4 border-t border-line space-y-1.5 text-[15px]">
                    <div class="flex justify-between"><dt class="text-muted">{{ __('Subtotal') }}</dt><dd class="tabular-nums">{{ money($o->subtotal_minor, $o->currency) }}</dd></div>
                    @if ($o->discount_minor)<div class="flex justify-between"><dt class="text-muted">{{ __('Discount') }}</dt><dd class="tabular-nums">−{{ money($o->discount_minor, $o->currency) }}</dd></div>@endif
                    @if ($o->tax_minor)<div class="flex justify-between"><dt class="text-muted">{{ __('Tax') }}</dt><dd class="tabular-nums">{{ money($o->tax_minor, $o->currency) }}</dd></div>@endif
                    <div class="flex justify-between text-lg font-bold pt-1"><dt>{{ __('Total') }}</dt><dd class="tabular-nums">{{ money($o->total_minor, $o->currency) }}</dd></div>
                    <div class="flex justify-between text-[13px] text-muted"><dt>{{ __('≈ in riel at :r', ['r' => number_format((float) $rate)]) }}</dt>
                        <dd class="tabular-nums">{{ $o->currency === 'USD' ? money(\App\Support\Money::convert($o->total_minor, 'USD', 'KHR', (string) $o->exchange_rate), 'KHR') : '' }}</dd></div>
                </dl>
            </section>

            @if ($o->note || $o->customer_name || $o->delivery_address)
                <section class="card card-pad text-[15px] space-y-1">
                    @if ($o->customer_name)<p><span class="text-muted">{{ __('Customer') }}:</span> {{ $o->customer_name }} {{ $o->customer_phone }}</p>@endif
                    @if ($o->delivery_address)<p><span class="text-muted">{{ __('Deliver to') }}:</span> {{ $o->delivery_address }}</p>@endif
                    @if ($o->note)<p><span class="text-muted">{{ __('Note') }}:</span> {{ $o->note }}</p>@endif
                </section>
            @endif

            <section class="card card-pad" aria-labelledby="hist-title">
                <h2 id="hist-title" class="section-title">{{ __('History') }}</h2>
                <ol class="mt-3 relative border-l border-line ml-1.5 space-y-4">
                    @foreach ($o->history as $h)
                        <li class="pl-5 relative">
                            <span class="absolute -left-[5px] top-1.5 h-2.5 w-2.5 rounded-full {{ $loop->last ? 'bg-ink' : 'bg-gray' }}"></span>
                            <p class="text-[15px] font-medium">{{ __('order_status.'.$h->to_status) }}</p>
                            <p class="text-[13px] text-muted">{{ local_time($h->created_at) }}{{ $h->user ? ' · '.$h->user->name : ' · '.__('Customer') }}{{ $h->note ? ' · '.$h->note : '' }}</p>
                        </li>
                    @endforeach
                </ol>
            </section>
        </div>

        <div class="space-y-4">
            @if ($next && ($this->can('orders.manage') || $this->can('kitchen.view')))
                <section class="card card-pad space-y-3">
                    <h2 class="section-title">{{ __('Update status') }}</h2>
                    <div class="grid grid-cols-2 gap-2">
                        @foreach ($next as $n)
                            @php($danger = in_array($n->value, ['rejected', 'cancelled'], true))
                            @if (! $danger || $this->can($n->value === 'cancelled' ? 'orders.cancel' : 'orders.manage'))
                                <button wire:click="move('{{ $n->value }}')" @if ($danger) wire:confirm="{{ __('Are you sure?') }}" @endif
                                        class="btn {{ $danger ? 'btn-danger' : ($loop->first ? 'btn-primary' : 'btn-secondary') }}">{{ $n->label() }}</button>
                            @endif
                        @endforeach
                    </div>
                    <input wire:model="note" class="input h-9 text-sm" placeholder="{{ __('Optional note / reason') }}" aria-label="{{ __('Note') }}">
                </section>
            @endif

            <section class="card card-pad" aria-labelledby="pay-title">
                <div class="flex items-center justify-between">
                    <h2 id="pay-title" class="section-title">{{ __('Payment') }}</h2>
                    <span class="badge {{ $o->payment_status === 'paid' ? 'badge-positive' : '' }}">{{ __('payment_status.'.$o->payment_status) }}</span>
                </div>
                <dl class="mt-3 space-y-1.5 text-[15px]">
                    <div class="flex justify-between"><dt class="text-muted">{{ __('Paid') }}</dt><dd class="tabular-nums">{{ money($o->paid_minor, $o->currency) }}</dd></div>
                    <div class="flex justify-between"><dt class="text-muted">{{ __('Balance') }}</dt><dd class="tabular-nums font-semibold">{{ money($o->balanceMinor(), $o->currency) }}</dd></div>
                    @if ($o->refunded_minor)<div class="flex justify-between"><dt class="text-muted">{{ __('Refunded') }}</dt><dd class="tabular-nums text-negative">{{ money($o->refunded_minor, $o->currency) }}</dd></div>@endif
                </dl>
                @if ($o->payments->isNotEmpty())
                    <ul class="mt-3 divide-hair text-sm">
                        @foreach ($o->payments as $p)
                            <li class="py-2.5">
                                <div class="flex justify-between gap-2">
                                    <span>{{ __(config('kbi.payment_methods.'.$p->method.'.label')) }}
                                        @if ($p->currency !== $o->currency)<span class="text-muted">({{ money($p->tendered_minor, $p->currency) }})</span>@endif</span>
                                    <span class="tabular-nums">{{ money($p->amount_minor, $o->currency) }}</span>
                                </div>
                                <div class="flex items-center justify-between gap-2 mt-0.5">
                                    <span class="text-[12.5px] {{ $p->status === 'verified' ? 'text-positive' : ($p->status === 'pending' ? 'text-caution' : 'text-negative') }}">
                                        {{ __('paystatus.'.$p->status) }}{{ $p->provider_reference ? ' · '.$p->provider_reference : '' }}</span>
                                    @if ($p->status === 'pending' && $this->can('payments.verify'))
                                        <span class="flex gap-1">
                                            <button wire:click="$set('verifyId', {{ $p->id }})" class="btn btn-secondary btn-sm !h-7">{{ __('Verify') }}</button>
                                            <button wire:click="failPayment({{ $p->id }})" wire:confirm="{{ __('Mark this payment as failed?') }}" class="btn btn-ghost btn-sm !h-7">{{ __('Failed') }}</button>
                                        </span>
                                    @endif
                                </div>
                            </li>
                        @endforeach
                    </ul>
                @endif
                <div class="mt-4 grid gap-2">
                    @if ($o->balanceMinor() > 0 && ! in_array($o->status->value, ['cancelled', 'rejected'], true) && ($this->can('orders.manage') || $this->can('pos.use')))
                        <button wire:click="openPay" class="btn btn-primary">{{ __('Record payment') }}</button>
                        @if ($this->can('debts.manage') && $o->payment_status !== 'credit')
                            <button wire:click="$set('showCredit', true)" class="btn btn-secondary">{{ __('Put on credit') }}</button>
                        @endif
                    @endif
                    @if ($o->status === \App\Enums\OrderStatus::Completed && $o->paid_minor > $o->refunded_minor && $this->can('refunds.process'))
                        <button wire:click="$set('showRefund', true)" class="btn btn-danger">{{ __('Refund') }}</button>
                    @endif
                </div>
            </section>
        </div>
    </div>

    <x-modal wire:model="showPay" :title="__('Record payment')">
        <form wire:submit="recordPayment" class="space-y-4">
            <x-field :label="__('Method')" for="pm" error="payMethod">
                <select id="pm" wire:model.live="payMethod" class="input">
                    @foreach ($methods as $m)<option value="{{ $m }}">{{ __(config('kbi.payment_methods.'.$m.'.label')) }}</option>@endforeach
                </select>
            </x-field>
            <div class="grid grid-cols-3 gap-3">
                <x-field class="col-span-2" :label="__('Amount received')" for="pa" error="payAmount"><input id="pa" wire:model="payAmount" class="input tabular-nums" inputmode="decimal"></x-field>
                <x-field :label="__('Currency')" for="pc"><select id="pc" wire:model.live="payCurrency" class="input"><option>USD</option><option>KHR</option></select></x-field>
            </div>
            @if (in_array($payMethod, ['bank_transfer', 'khqr', 'aba_payway'], true))
                <x-field :label="__('Transaction reference')" for="pr" error="payReference" :hint="$payMethod === 'bank_transfer' ? __('Required. Copy it from the transfer confirmation.') : __('KHQR / PayWay payments stay pending until verified with the bank reference.')">
                    <input id="pr" wire:model="payReference" class="input">
                </x-field>
            @endif
            <p class="text-[13px] text-muted">{{ __('Exchange rate: 1 USD = :r KHR. Cash above the balance is treated as change.', ['r' => number_format((float) $rate)]) }}</p>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('showPay', false)">{{ __('Cancel') }}</button><button class="btn btn-primary" wire:loading.attr="disabled">{{ __('Save payment') }}</button></div>
        </form>
    </x-modal>

    <x-modal wire:model="verifyId" :title="__('Verify payment')">
        <form wire:submit="verify" class="space-y-4">
            <p class="text-[15px] text-muted">{{ __('Only verify after you have confirmed the money arrived in your bank or KHQR account. Enter the transaction reference shown there.') }}</p>
            <x-field :label="__('Transaction reference')" for="vr" error="verifyReference"><input id="vr" wire:model="verifyReference" class="input" required></x-field>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('verifyId', null)">{{ __('Cancel') }}</button><button class="btn btn-primary">{{ __('Confirm received') }}</button></div>
        </form>
    </x-modal>

    <x-modal wire:model="showCredit" :title="__('Put on credit')">
        <form wire:submit="putOnCredit" class="space-y-4">
            <p class="text-[15px] text-muted">{{ __('The remaining :amount is added to the customer’s debt book. The sale is counted once; later repayments are not counted as new sales.', ['amount' => money($o->balanceMinor(), $o->currency)]) }}</p>
            <x-field :label="__('Customer')" for="cc" error="creditCustomer">
                <select id="cc" wire:model="creditCustomer" class="input"><option value="">{{ __('Choose…') }}</option>
                    @foreach ($customers as $c)<option value="{{ $c->id }}">{{ $c->name }} {{ $c->phone }}</option>@endforeach</select>
            </x-field>
            <x-field :label="__('Due date (optional)')" for="cd" error="creditDue"><input id="cd" type="date" wire:model="creditDue" class="input"></x-field>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('showCredit', false)">{{ __('Cancel') }}</button><button class="btn btn-primary">{{ __('Add to debt book') }}</button></div>
        </form>
    </x-modal>

    <x-modal wire:model="showRefund" :title="__('Refund')">
        <form wire:submit="refund" class="space-y-4">
            <x-field :label="__('Amount')" for="ra" error="refundAmount"><input id="ra" wire:model="refundAmount" class="input tabular-nums" inputmode="decimal"></x-field>
            <x-field :label="__('Reason')" for="rr" error="refundReason"><input id="rr" wire:model="refundReason" class="input" required></x-field>
            <label class="flex items-center gap-2 text-[15px]"><input type="checkbox" wire:model="refundRestock" class="checkbox"> {{ __('Return items to stock (full refunds only)') }}</label>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('showRefund', false)">{{ __('Cancel') }}</button><button class="btn btn-danger">{{ __('Refund') }}</button></div>
        </form>
    </x-modal>
</div>
