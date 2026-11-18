<!DOCTYPE html>
<html lang="{{ app()->getLocale() }}">
<head>
    <meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta name="robots" content="noindex">
    <title>{{ __('Receipt') }} {{ $order->displayNumber() }}</title>
    @vite(['resources/css/app.css'])
    <style>@page { size: 80mm auto; margin: 4mm; } @media print { body { width: 72mm; } }</style>
</head>
<body class="bg-mist print:bg-white">
<div class="mx-auto my-6 print:my-0 max-w-[340px] bg-white p-5 print:p-0 rounded-[var(--radius-card)] text-[13px] leading-relaxed">
    <div class="text-center">
        <p class="text-base font-bold">{{ $business->displayName() }}</p>
        @if ($business->address)<p class="text-muted">{{ $business->address }}</p>@endif
        @if ($business->phone)<p class="text-muted">{{ $business->phone }}</p>@endif
    </div>
    <div class="mt-3 pt-3 border-t border-dashed border-gray flex justify-between"><span>{{ __('Receipt') }} {{ $order->displayNumber() }}</span><span>{{ local_time($order->completed_at ?? $order->created_at, 'd/m/Y H:i') }}</span></div>
    <p class="text-muted">{{ __('order_channel.'.$order->channel) }}@if ($order->table) · {{ __('Table :t', ['t' => $order->table->name]) }}@endif @if ($order->placedBy) · {{ $order->placedBy->name }}@endif</p>
    <table class="w-full mt-3 pt-3 border-t border-dashed border-gray">
        @foreach ($order->items as $it)
            <tr class="align-top"><td class="py-1 pr-2">{{ $it->quantity }}×</td>
                <td class="py-1">{{ $it->name() }}@if ($it->variant_name) ({{ $it->variant_name }})@endif
                    @foreach ($it->modifiers as $m)<span class="block text-muted">+ {{ $m->name() }}</span>@endforeach</td>
                <td class="py-1 text-right tabular-nums whitespace-nowrap">{{ money($it->line_total_minor, $order->currency) }}</td></tr>
        @endforeach
    </table>
    <dl class="mt-3 pt-3 border-t border-dashed border-gray space-y-0.5">
        <div class="flex justify-between"><dt>{{ __('Subtotal') }}</dt><dd class="tabular-nums">{{ money($order->subtotal_minor, $order->currency) }}</dd></div>
        @if ($order->discount_minor)<div class="flex justify-between"><dt>{{ __('Discount') }}</dt><dd class="tabular-nums">−{{ money($order->discount_minor, $order->currency) }}</dd></div>@endif
        @if ($order->tax_minor)<div class="flex justify-between"><dt>{{ __('Tax') }}{{ $business->tax_inclusive ? ' ('.__('included').')' : '' }}</dt><dd class="tabular-nums">{{ money($order->tax_minor, $order->currency) }}</dd></div>@endif
        <div class="flex justify-between text-base font-bold"><dt>{{ __('Total') }}</dt><dd class="tabular-nums">{{ money($order->total_minor, $order->currency) }}</dd></div>
        @if ($order->currency === 'USD')
            <div class="flex justify-between text-muted"><dt>{{ __('In riel') }} (1$ = {{ number_format((float) $order->exchange_rate) }}៛)</dt><dd class="tabular-nums">{{ money(\App\Support\Money::convert($order->total_minor, 'USD', 'KHR', (string) $order->exchange_rate), 'KHR') }}</dd></div>
        @endif
        @foreach ($order->payments as $p)
            <div class="flex justify-between"><dt>{{ __(config('kbi.payment_methods.'.$p->method.'.label')) }}</dt><dd class="tabular-nums">{{ money($p->tendered_minor, $p->currency) }}</dd></div>
        @endforeach
        @if ($order->balanceMinor() > 0)<div class="flex justify-between font-semibold"><dt>{{ $order->payment_status === 'credit' ? __('On credit') : __('Balance due') }}</dt><dd class="tabular-nums">{{ money($order->balanceMinor(), $order->currency) }}</dd></div>@endif
    </dl>
    <p class="mt-4 text-center text-muted">{{ __('Thank you!') }} · អរគុណ!</p>
    <div class="mt-5 flex gap-2 justify-center no-print">
        <button onclick="window.print()" class="btn btn-primary btn-sm">{{ __('Print') }}</button>
        <button onclick="window.close()" class="btn btn-secondary btn-sm">{{ __('Close') }}</button>
    </div>
</div>
</body>
</html>
