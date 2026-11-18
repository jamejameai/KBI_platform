<!DOCTYPE html>
<html lang="{{ app()->getLocale() }}">
<head>
    <meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta name="robots" content="noindex">
    <title>{{ __('Table QR codes') }} · {{ tenant()->name }}</title>
    @vite(['resources/css/app.css'])
    <style>@page { size: A4; margin: 12mm; } .qr svg { width: 100%; height: auto; }</style>
</head>
<body class="bg-white">
<div class="no-print sticky top-0 bg-white border-b border-line px-6 py-3 flex items-center justify-between">
    <p class="font-semibold">{{ __('Table QR codes') }} — {{ $tables->count() }}</p>
    <button onclick="window.print()" class="btn btn-primary btn-sm">{{ __('Print') }}</button>
</div>
<div class="grid grid-cols-2 sm:grid-cols-3 gap-6 p-6">
    @foreach ($tables as $t)
        <div class="rounded-2xl ring-1 ring-line p-5 text-center break-inside-avoid">
            <p class="text-[13px] text-muted">{{ tenant()->displayName() }}</p>
            <p class="text-2xl font-bold mt-1">{{ __('Table :t', ['t' => $t->name]) }}</p>
            <div class="qr mt-3">{!! \App\Http\Controllers\TableQrController::svgFor($t->menuUrl(), 260) !!}</div>
            <p class="mt-2 text-[13px] font-medium">ស្កេនដើម្បីកុម្ម៉ង់ · Scan to order</p>
        </div>
    @endforeach
</div>
</body>
</html>
