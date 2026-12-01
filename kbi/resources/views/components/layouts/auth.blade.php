@props(['title' => null, 'wide' => false])
<!DOCTYPE html>
<html lang="{{ app()->getLocale() }}">
<head>@include('partials.head', ['title' => $title])</head>
<body class="min-h-screen bg-mist">
<div class="min-h-screen flex flex-col">
    <header class="h-16 px-5 flex items-center justify-between max-w-6xl w-full mx-auto">
        <a href="{{ route('home') }}" aria-label="KBI home"><x-logo :size="34" /></a>
        <x-lang-switch />
    </header>
    <main class="flex-1 grid place-items-center px-4 py-10">
        <div class="w-full {{ $wide ? 'max-w-[920px] auth-page' : 'max-w-md animate-[fade-up_var(--duration-slow)_var(--ease-out)_both]' }}">{{ $slot }}</div>
    </main>
</div>
<x-toasts />
</body>
</html>
