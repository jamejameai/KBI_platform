@props(['title' => null, 'description' => null])
<!DOCTYPE html>
<html lang="{{ app()->getLocale() }}" class="scroll-smooth">
<head>
    @include('partials.head', ['title' => $title, 'description' => $description, 'canonical' => url()->current(), 'og' => asset('images/kbi-logo.png')])
</head>
<body class="min-h-screen flex flex-col">
<a href="#main" class="sr-only focus:not-sr-only focus:fixed focus:top-3 focus:left-3 focus:z-50 btn btn-primary">{{ __('Skip to content') }}</a>

<header x-data="{ open: false, scrolled: false }" @scroll.window="scrolled = window.scrollY > 8"
        :class="scrolled ? 'bg-white/90 backdrop-blur-md shadow-[0_1px_0_var(--color-line)]' : 'bg-white'"
        class="sticky top-0 z-40 transition-[background-color,box-shadow] duration-[var(--duration-base)]">
    <nav class="mx-auto max-w-6xl h-16 px-5 flex items-center gap-6" aria-label="{{ __('Main') }}">
        <a href="{{ route('home') }}" class="shrink-0" aria-label="KBI home"><x-logo :size="34" /></a>
        <div class="hidden lg:flex items-center gap-1 text-[15px]">
            @foreach ([['features', __('Features')], ['solutions', __('Solutions')], ['pricing', __('Pricing')], ['demo', __('AI demo')], ['about', __('About')]] as [$r, $label])
                <a href="{{ route($r) }}" class="px-3 py-2 rounded-lg font-medium {{ request()->routeIs($r) ? 'text-ink' : 'text-muted hover:text-ink' }} transition-colors"
                   @if (request()->routeIs($r)) aria-current="page" @endif>{{ $label }}</a>
            @endforeach
        </div>
        <div class="ml-auto hidden sm:flex items-center gap-2">
            <x-lang-switch />
            @auth
                <a href="{{ auth()->user()->isPlatformAdmin() && ! auth()->user()->activeMemberships()->exists() ? route('admin.overview') : route('app.dashboard') }}" class="btn btn-primary btn-sm">{{ __('Open KBI') }}</a>
            @else
                <a href="{{ route('login') }}" class="btn btn-ghost btn-sm">{{ __('Log in') }}</a>
                <a href="{{ route('register') }}" class="btn btn-primary btn-sm">{{ __('Start free') }}</a>
            @endauth
        </div>
        <button type="button" class="ml-auto sm:ml-0 lg:hidden btn btn-ghost btn-icon" @click="open = !open" :aria-expanded="open" aria-controls="mobile-nav" aria-label="{{ __('Menu') }}">
            <span x-show="!open">{{ icon_svg('menu') }}</span><span x-show="open" x-cloak>{{ icon_svg('x') }}</span>
        </button>
    </nav>
    <div id="mobile-nav" x-show="open" x-cloak x-collapse class="lg:hidden border-t border-line bg-white">
        <div class="px-5 py-4 flex flex-col gap-1">
            @foreach ([['features', __('Features')], ['solutions', __('Solutions')], ['pricing', __('Pricing')], ['demo', __('AI demo')], ['about', __('About')], ['contact', __('Contact')]] as [$r, $label])
                <a href="{{ route($r) }}" class="py-2.5 text-[17px] font-medium">{{ $label }}</a>
            @endforeach
            <div class="flex items-center gap-2 pt-3 mt-2 border-t border-line">
                <x-lang-switch />
                @auth
                    <a href="{{ route('app.dashboard') }}" class="btn btn-primary btn-sm ml-auto">{{ __('Open KBI') }}</a>
                @else
                    <a href="{{ route('login') }}" class="btn btn-secondary btn-sm ml-auto">{{ __('Log in') }}</a>
                    <a href="{{ route('register') }}" class="btn btn-primary btn-sm">{{ __('Start free') }}</a>
                @endauth
            </div>
        </div>
    </div>
</header>

<main id="main" class="flex-1">{{ $slot }}</main>

<footer class="bg-mist mt-24">
    <div class="mx-auto max-w-6xl px-5 py-14 grid gap-10 sm:grid-cols-2 lg:grid-cols-4">
        <div class="space-y-3">
            <x-logo :size="34" wordmark />
            <p class="text-sm text-muted max-w-xs">{{ __('Built in Cambodia for Cambodian businesses. Khmer and English.') }}</p>
        </div>
        <div>
            <p class="text-sm font-semibold mb-3">{{ __('Product') }}</p>
            <ul class="space-y-2 text-sm text-muted">
                <li><a class="hover:text-ink" href="{{ route('features') }}">{{ __('Features') }}</a></li>
                <li><a class="hover:text-ink" href="{{ route('pricing') }}">{{ __('Pricing') }}</a></li>
                <li><a class="hover:text-ink" href="{{ route('demo') }}">{{ __('AI demo') }}</a></li>
                <li><a class="hover:text-ink" href="{{ route('download') }}">{{ __('Download') }}</a></li>
            </ul>
        </div>
        <div>
            <p class="text-sm font-semibold mb-3">{{ __('Company') }}</p>
            <ul class="space-y-2 text-sm text-muted">
                <li><a class="hover:text-ink" href="{{ route('about') }}">{{ __('About') }}</a></li>
                <li><a class="hover:text-ink" href="{{ route('solutions') }}">{{ __('Solutions') }}</a></li>
                <li><a class="hover:text-ink" href="{{ route('contact') }}">{{ __('Contact') }}</a></li>
            </ul>
        </div>
        <div>
            <p class="text-sm font-semibold mb-3">{{ __('Language') }}</p>
            <x-lang-switch class="!px-0" />
        </div>
    </div>
    <div class="mx-auto max-w-6xl px-5 pb-10 text-[13px] text-muted">© {{ date('Y') }} KBI — Khmer Business Intelligence</div>
</footer>
<x-toasts />
</body>
</html>
