<!DOCTYPE html>
<html lang="{{ app()->getLocale() }}">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
    <meta name="robots" content="noindex">
    <title>@yield('code') · @yield('title') · KBI</title>
    <link rel="icon" type="image/png" href="/favicon.png">
    @vite(['resources/css/app.css'])
</head>
<body class="min-h-screen bg-mist text-ink antialiased flex flex-col">
    <header class="h-16 px-5 flex items-center justify-between max-w-5xl w-full mx-auto">
        <a href="/" aria-label="KBI home" class="inline-flex items-center gap-2.5">
            <img src="/images/kbi-logo.png" alt="" width="30" height="30" class="h-8 w-8 rounded-lg object-contain">
            <span class="font-bold tracking-tight">KBI</span>
        </a>
    </header>
    <main class="flex-1 grid place-items-center px-4 pb-16">
        <div class="card card-pad sm:p-8 max-w-md w-full text-center space-y-4">
            <p class="text-xs font-semibold uppercase tracking-widest text-muted tabular-nums">@yield('code')</p>
            <h1 class="text-2xl font-bold leading-snug">@yield('title')</h1>
            <p class="text-[15px] text-muted">@yield('message')</p>
            <div class="pt-2 flex flex-col sm:flex-row gap-2 justify-center">
                @yield('actions')
                <a href="/" class="btn btn-primary">{{ __('Back to home') }}</a>
            </div>
        </div>
    </main>
</body>
</html>
