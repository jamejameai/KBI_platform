@props(['title' => null, 'description' => null])
<!DOCTYPE html>
<html lang="{{ app()->getLocale() }}" class="scroll-smooth">
<head>
    @include('partials.head', ['title' => $title, 'description' => $description, 'canonical' => url()->current(), 'og' => asset('images/kbi-logo.png')])
    @livewireStyles
</head>
<body class="min-h-screen flex flex-col">
<a href="#main" class="sr-only focus:not-sr-only focus:fixed focus:top-3 focus:left-3 focus:z-50 btn btn-primary">{{ __('Skip to content') }}</a>

<header x-data="kbiNav" class="site-nav" :class="{ 'is-scrolled': scrolled, 'is-hidden': hidden, 'is-open': open }" @keydown.escape.window="open = false" @kbi-auth-open.window="open = false">
    @php($links = [['features', __('Features')], ['solutions', __('Solutions')], ['pricing', __('Pricing')], ['demo', __('AI demo')], ['about', __('About')]])
    <div class="site-nav-bar">
        <nav class="site-nav-inner" aria-label="{{ __('Main') }}">
            <a href="{{ route('home') }}" class="site-nav-logo" aria-label="KBI — {{ __('Home') }}">
                <img src="{{ asset('images/kbi-logo-wordmark.png') }}" alt="" width="54" height="30" decoding="async">
                <span class="site-nav-tagline" aria-hidden="true">Khmer Business<br>Intelligence</span>
            </a>
            <div class="site-nav-links" x-ref="links" @mouseleave="pill.o = 0">
                <span class="site-nav-pill" :style="`transform: translateX(${pill.x}px); width: ${pill.w}px; opacity: ${pill.o}`" aria-hidden="true"></span>
                @foreach ($links as [$r, $label])
                    <a href="{{ route($r) }}" class="site-nav-link {{ request()->routeIs($r) ? 'is-active' : '' }}" @mouseenter="hover($el)" @focus="hover($el)"
                       @if (request()->routeIs($r)) aria-current="page" @endif>{{ $label }}</a>
                @endforeach
            </div>
            <div class="site-nav-actions">
            <div class="hidden sm:flex items-center gap-1">
                <x-lang-switch class="!h-9 !px-3 !text-[14px] text-muted hover:text-ink" />
                <span class="h-5 w-px bg-line mx-1.5" aria-hidden="true"></span>
                @auth
                    <a href="{{ auth()->user()->isPlatformAdmin() && ! auth()->user()->activeMemberships()->exists() ? route('admin.overview') : route('app.dashboard') }}" class="btn btn-primary btn-sm !h-9 !px-4 group">{{ __('Open KBI') }} <span class="transition-transform duration-[var(--duration-base)] group-hover:translate-x-0.5" aria-hidden="true">→</span></a>
                @else
                    <a href="{{ route('login') }}" class="btn btn-ghost btn-sm !h-9 !px-3.5 !text-[14px]">{{ __('Log in') }}</a>
                    <a href="{{ route('register') }}" class="btn btn-primary btn-sm !h-9 !px-4 !text-[14px] group">{{ __('Start free') }} <span class="transition-transform duration-[var(--duration-base)] group-hover:translate-x-0.5" aria-hidden="true">→</span></a>
                @endauth
            </div>
            <button type="button" class="site-nav-burger sm:ml-2" @click="open = !open" :aria-expanded="open.toString()" aria-controls="mobile-nav" aria-label="{{ __('Menu') }}">
                <span></span><span></span>
            </button>
            </div>
        </nav>
    </div>

    <div id="mobile-nav" class="site-nav-sheet" x-show="open" x-cloak
         x-transition:enter="transition duration-300 ease-[var(--ease-out)]" x-transition:enter-start="opacity-0" x-transition:enter-end="opacity-100"
         x-transition:leave="transition duration-200 ease-[var(--ease-in)]" x-transition:leave-start="opacity-100" x-transition:leave-end="opacity-0">
        <nav class="flex flex-col" aria-label="{{ __('Menu') }}">
            @foreach ([...$links, ['contact', __('Contact')]] as $i => [$r, $label])
                <a href="{{ route($r) }}" class="site-nav-sheet-link" style="--i: {{ $i }}" @click="open = false"
                   @if (request()->routeIs($r)) aria-current="page" @endif>{{ $label }} <span aria-hidden="true">→</span></a>
            @endforeach
        </nav>
        <div class="mt-auto pt-6 border-t border-line flex flex-col gap-3">
            @auth
                <a href="{{ route('app.dashboard') }}" class="btn btn-primary btn-lg w-full">{{ __('Open KBI') }}</a>
            @else
                <a href="{{ route('register') }}" class="btn btn-primary btn-lg w-full">{{ __('Start free') }}</a>
                <a href="{{ route('login') }}" class="btn btn-secondary btn-lg w-full">{{ __('Log in') }}</a>
            @endauth
            <x-lang-switch class="self-center" />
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
@guest
    <x-auth.modal />
@endguest
<x-toasts />
@livewireScripts
</body>
</html>
