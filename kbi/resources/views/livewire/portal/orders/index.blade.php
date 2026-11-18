<div wire:poll.15s x-data x-init="window.kbiRealtime?.().then(e => e?.private('business.{{ tenant()->id }}.orders').listen('.order.placed', () => $wire.$refresh()).listen('.order.status', () => $wire.$refresh()))">
    <x-page-header :title="__('Orders')" :subtitle="__('Point of sale, QR table and online orders in one place.')">
        <x-slot:actions>
            @if ($canManage)<a href="{{ route('app.pos') }}" wire:navigate class="btn btn-primary">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('New sale') }}</a>@endif
        </x-slot:actions>
    </x-page-header>

    <div class="flex flex-wrap gap-2 mb-4">
        <div class="segmented" role="tablist" aria-label="{{ __('Status') }}">
            @foreach (['open' => __('Open'), 'new' => __('New'), 'completed' => __('Completed'), 'cancelled' => __('Cancelled'), 'all' => __('All')] as $k => $label)
                <button type="button" role="tab" wire:click="$set('status', '{{ $k }}')" aria-selected="{{ $status === $k ? 'true' : 'false' }}">
                    {{ $label }}@if ($k === 'new' && ($counts['new'] ?? 0)) <span class="ml-1 tabular-nums">{{ $counts['new'] }}</span>@endif
                </button>
            @endforeach
        </div>
        <select wire:model.live="channel" class="input !h-10 w-auto" aria-label="{{ __('Source') }}">
            <option value="">{{ __('All sources') }}</option>
            @foreach (\App\Services\OrderService::CHANNELS as $c)<option value="{{ $c }}">{{ __('order_channel.'.$c) }}</option>@endforeach
        </select>
        @if ($branches->count() > 1)
            <select wire:model.live="branch" class="input !h-10 w-auto" aria-label="{{ __('Branch') }}">
                <option value="">{{ __('All branches') }}</option>
                @foreach ($branches as $br)<option value="{{ $br->id }}">{{ $br->name }}</option>@endforeach
            </select>
        @endif
        @if ($tables->isNotEmpty())
            <select wire:model.live="table" class="input !h-10 w-auto" aria-label="{{ __('Table') }}">
                <option value="">{{ __('All tables') }}</option>
                @foreach ($tables as $t)<option value="{{ $t->id }}">{{ $t->name }}</option>@endforeach
            </select>
        @endif
        <input type="date" wire:model.live="date" class="input !h-10 w-auto" aria-label="{{ __('Date') }}">
    </div>

    <div class="card overflow-hidden">
        @if ($orders->isEmpty())
            <x-empty icon="receipt" :title="__('No orders here')" :text="__('New orders appear automatically — no need to refresh.')" />
        @else
            <div class="overflow-x-auto">
                <table class="table">
                    <thead><tr><th>{{ __('Order') }}</th><th>{{ __('Source') }}</th><th class="hidden md:table-cell">{{ __('Customer / table') }}</th>
                        <th>{{ __('Status') }}</th><th class="hidden sm:table-cell">{{ __('Payment') }}</th><th class="text-right">{{ __('Total') }}</th><th class="hidden lg:table-cell text-right">{{ __('Placed') }}</th><th><span class="sr-only">{{ __('Actions') }}</span></th></tr></thead>
                    <tbody>
                    @foreach ($orders as $o)
                        <tr wire:key="o-{{ $o->id }}">
                            <td class="font-semibold tabular-nums"><a href="{{ route('app.orders.show', $o) }}" wire:navigate class="hover:underline underline-offset-4">{{ $o->displayNumber() }}</a>
                                <span class="block text-[12.5px] font-normal text-muted">{{ trans_choice(':n item|:n items', $o->items_count, ['n' => $o->items_count]) }}</span></td>
                            <td class="text-muted">{{ __('order_channel.'.$o->channel) }}</td>
                            <td class="hidden md:table-cell">{{ $o->table ? __('Table :t', ['t' => $o->table->name]) : ($o->customer_name ?: '—') }}</td>
                            <td><x-order-status :status="$o->status" /></td>
                            <td class="hidden sm:table-cell"><span class="badge {{ $o->payment_status === 'paid' ? 'badge-positive' : '' }}">{{ __('payment_status.'.$o->payment_status) }}</span></td>
                            <td class="text-right tabular-nums font-medium">{{ money($o->total_minor, $o->currency) }}</td>
                            <td class="hidden lg:table-cell text-right text-muted tabular-nums">{{ local_time($o->created_at, 'd M, H:i') }}</td>
                            <td class="text-right whitespace-nowrap">
                                @if ($canManage && $o->status === \App\Enums\OrderStatus::New)
                                    <button wire:click="move({{ $o->id }}, 'accepted')" class="btn btn-primary btn-sm">{{ __('Accept') }}</button>
                                @endif
                            </td>
                        </tr>
                    @endforeach
                    </tbody>
                </table>
            </div>
            <div class="px-4 py-3 border-t border-line">{{ $orders->links() }}</div>
        @endif
    </div>
</div>
