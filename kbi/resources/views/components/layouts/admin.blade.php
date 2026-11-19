@props(['title' => null])
@php
    $super = auth()->user()->platform_role === 'super_admin';
    $nav = [
        ['admin.overview', 'activity', __('Overview'), true],
        ['admin.businesses', 'building-2', __('Businesses'), true],
        ['admin.users', 'users', __('Users'), true],
        ['admin.plans', 'credit-card', __('Plans'), $super],
        ['admin.cms', 'file-text', __('Website content'), true],
        ['admin.inbox', 'mail', __('Inbox'), true],
        ['admin.releases', 'smartphone', __('App releases'), $super],
        ['admin.ai', 'angkor-ai', __('AI'), $super],
        ['admin.audit', 'shield', __('Audit log'), true],
    ];
@endphp
<!DOCTYPE html>
<html lang="{{ app()->getLocale() }}">
<head>
    @include('partials.head', ['title' => $title])
    <meta name="robots" content="noindex, nofollow">
</head>
<body class="min-h-screen bg-mist" x-data="{ nav: false }">
<div x-show="nav" x-cloak x-transition.opacity class="fixed inset-0 z-40 bg-ink/30 lg:hidden" @click="nav = false"></div>
<aside class="fixed z-50 inset-y-0 left-0 w-[248px] bg-ink text-white flex flex-col transition-transform duration-[var(--duration-base)] -translate-x-full lg:translate-x-0"
       :class="nav && '!translate-x-0'" aria-label="{{ __('Admin navigation') }}">
    <div class="px-5 pt-6 pb-5 flex items-center gap-3">
        <span class="grid place-items-center h-9 w-9 rounded-lg bg-white"><x-logo :size="28" /></span>
        <span><span class="block font-semibold">KBI Platform</span><span class="block text-[12px] text-white/60">{{ __('Administration') }}</span></span>
    </div>
    <nav class="flex-1 px-3 space-y-0.5 overflow-y-auto">
        @foreach ($nav as [$route, $icon, $label, $show])
            @if ($show)
                <a href="{{ route($route) }}" wire:navigate
                   class="flex items-center gap-3 h-10 px-3 rounded-[var(--radius-md)] text-[15px] font-medium transition-colors {{ request()->routeIs($route.'*') ? 'bg-white/12 text-white' : 'text-white/65 hover:text-white hover:bg-white/8' }}"
                   @if (request()->routeIs($route.'*')) aria-current="page" @endif>
                    {{ icon_svg($icon, 'h-[18px] w-[18px]') }}{{ $label }}
                </a>
            @endif
        @endforeach
    </nav>
    <div class="px-5 py-4 border-t border-white/10 text-sm">
        <p class="truncate">{{ auth()->user()->email }}</p>
        <p class="text-white/60 text-[12.5px]">{{ $super ? __('Super admin') : __('Support') }}</p>
        <form method="POST" action="{{ route('logout') }}" class="mt-3">@csrf
            <button class="inline-flex items-center gap-2 text-white/70 hover:text-white">{{ icon_svg('log-out', 'h-4 w-4') }} {{ __('Log out') }}</button>
        </form>
    </div>
</aside>
<div class="lg:pl-[248px]">
    <header class="lg:hidden sticky top-0 z-30 h-14 px-4 flex items-center gap-3 bg-mist/90 backdrop-blur-md">
        <button class="btn btn-ghost btn-icon" @click="nav = true" aria-label="{{ __('Open navigation') }}">{{ icon_svg('menu') }}</button>
        <span class="font-semibold">KBI Platform</span>
    </header>
    <main id="main" class="px-4 sm:px-8 py-6 sm:py-8 max-w-[1280px]">{{ $slot }}</main>
</div>
<x-toasts />
</body>
</html>
