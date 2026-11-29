@props(['title' => null, 'description' => null])
<!DOCTYPE html>
<html lang="{{ app()->getLocale() }}">
<head>
    @include('partials.head', ['title' => $title, 'description' => $description])
    <meta name="robots" content="noindex">
    @livewireStyles
    <script src="https://telegram.org/js/telegram-web-app.js"></script>
</head>
<body class="min-h-screen bg-mist text-ink antialiased">
{{ $slot }}
<x-toasts />
@livewireScripts
<script>
    (function () {
        const tg = window.Telegram && window.Telegram.WebApp;
        if (!tg) return;
        try {
            tg.ready();
            tg.expand();
        } catch (e) {}
    })();
</script>
</body>
</html>
