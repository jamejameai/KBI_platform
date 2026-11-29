@props(['title' => null])
@php
    $b = $currentBusiness;
    $m = $currentMembership;
    $perms = \App\Support\Permissions::for($m);
    $can = fn ($p) => in_array($p, $perms, true);
    $nav = [
        [__('Overview'), [
            ['app.dashboard', 'layout-dashboard', __('Dashboard'), $can('dashboard.view')],
            ['app.assistant', 'angkor-ai', __('Assistant'), $can('ai.use')],
        ]],
        [__('Sell'), [
            ['app.pos', 'shopping-cart', __('Point of sale'), $can('pos.use')],
            ['app.orders', 'receipt', __('Orders'), $can('orders.view')],
            ['app.kitchen', 'chef-hat', __('Kitchen'), $can('kitchen.view') && $b->hasCapability('kitchen')],
            ['app.appointments', 'calendar', __('Appointments'), $can('appointments.manage') && $b->hasCapability('appointments')],
            ['app.cash', 'banknote', __('Cash drawer'), $can('cash.manage')],
        ]],
        [__('Catalogue'), [
            ['app.products', 'package', __('Products'), $can('products.view')],
            ['app.inventory', 'boxes', __('Inventory'), $can('inventory.view')],
            ['app.menu', 'qr-code', __('Digital menu'), $can('menu.manage') && $b->hasCapability('menu')],
            ['app.tables', 'utensils', __('Tables'), $can('menu.manage') && $b->hasCapability('tables')],
            ['app.telegram', 'send', __('Telegram Mini App'), $can('menu.manage')],
        ]],
        [__('Money'), [
            ['app.customers', 'users', __('Customers'), $can('customers.view')],
            ['app.debts', 'book-open', __('Debt book'), $can('debts.manage')],
            ['app.expenses', 'wallet', __('Expenses'), $can('expenses.view')],
            ['app.reports', 'chart-column', __('Reports'), $can('reports.view')],
        ]],
        [__('Business'), [
            ['app.team', 'user-cog', __('Team'), $can('employees.manage')],
            ['app.settings', 'settings', __('Settings'), $can('settings.manage')],
            ['app.support', 'life-buoy', __('Help & support'), true],
        ]],
    ];
    $others = auth()->user()->activeMemberships()->where('business_id', '!=', $b->id)->with('business:id,name,slug')->get();
    $lapsed = app(\App\Services\EntitlementService::class)->isLapsed($b) && $m->role === 'owner';
    $unread = auth()->user()->unreadNotifications()->count();
@endphp
<!DOCTYPE html>
<html lang="{{ app()->getLocale() }}">
<head>
    @include('partials.head', ['title' => $title])
    <meta name="robots" content="noindex">
</head>
<body class="min-h-screen bg-mist" x-data="{ nav: false }">
<a href="#main" class="sr-only focus:not-sr-only focus:fixed focus:top-3 focus:left-3 focus:z-50 btn btn-primary">{{ __('Skip to content') }}</a>

{{-- Sidebar: static on desktop, drawer on smaller screens --}}
<div x-show="nav" x-cloak x-transition.opacity.duration.200ms class="fixed inset-0 z-40 bg-ink/30 lg:hidden" @click="nav = false" aria-hidden="true"></div>
<aside class="fixed z-50 inset-y-0 left-0 w-[264px] bg-mist flex flex-col transition-transform duration-[var(--duration-base)] ease-[var(--ease-out)] -translate-x-full lg:translate-x-0 no-print"
       :class="nav && '!translate-x-0 shadow-[var(--shadow-pop)] lg:shadow-none'" aria-label="{{ __('Workspace navigation') }}">
    <div class="px-4 pt-5 pb-3" x-data="{ open: false }">
        <button type="button" @click="open = !open" @click.outside="open = false" :aria-expanded="open"
                class="w-full flex items-center gap-3 p-2 rounded-[var(--radius-md)] hover:bg-white transition-colors text-left">
            @if ($b->logoUrl())
                <img src="{{ $b->logoUrl() }}" alt="" class="h-9 w-9 rounded-lg object-cover">
            @else
                <x-logo :size="36" />
            @endif
            <span class="min-w-0 flex-1">
                <span class="block text-[15px] font-semibold truncate">{{ $b->displayName() }}</span>
                <span class="block text-[12.5px] text-muted truncate">{{ __(ucfirst($m->role)) }}</span>
            </span>
            {{ icon_svg('chevron-down', 'h-4 w-4 text-muted') }}
        </button>
        <div x-show="open" x-cloak x-transition.origin.top.duration.150ms class="pop mt-2 p-1.5 absolute left-4 right-4 z-10">
            @foreach ($others as $o)
                <form method="POST" action="{{ route('app.switch', $o->business->slug) }}">@csrf
                    <button class="w-full text-left px-3 py-2 rounded-lg hover:bg-mist text-[15px]">{{ $o->business->name }}</button>
                </form>
            @endforeach
            <a href="{{ route('onboarding') }}" class="flex items-center gap-2 px-3 py-2 rounded-lg hover:bg-mist text-[15px]">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('New business') }}</a>
            <a href="{{ route('menu.show', $b->slug) }}" target="_blank" rel="noopener" class="flex items-center gap-2 px-3 py-2 rounded-lg hover:bg-mist text-[15px]">{{ icon_svg('store', 'h-4 w-4') }} {{ __('View public menu') }}</a>
        </div>
    </div>
    <nav class="flex-1 overflow-y-auto px-4 pb-4 space-y-5">
        @foreach ($nav as [$group, $items])
            @php($visible = array_filter($items, fn ($i) => $i[3]))
            @if ($visible)
                <div>
                    <p class="px-3 mb-1 text-[12px] font-semibold text-muted uppercase tracking-[0.08em]">{{ $group }}</p>
                    @foreach ($visible as [$route, $icon, $label])
                        <a href="{{ route($route) }}" wire:navigate class="nav-item" @if (request()->routeIs($route.'*')) aria-current="page" @endif>
                            {{ icon_svg($icon) }}<span>{{ $label }}</span>
                        </a>
                    @endforeach
                </div>
            @endif
        @endforeach
    </nav>
    <div class="px-4 py-3 border-t border-line flex items-center gap-2">
        <span class="min-w-0 flex-1 px-2">
            <span class="block text-sm font-medium truncate">{{ auth()->user()->name }}</span>
            <span class="block text-[12.5px] text-muted truncate">{{ auth()->user()->email }}</span>
        </span>
        <x-lang-switch compact />
        <form method="POST" action="{{ route('logout') }}">@csrf
            <button class="btn btn-ghost btn-icon btn-sm" aria-label="{{ __('Log out') }}" title="{{ __('Log out') }}">{{ icon_svg('log-out', 'h-4 w-4') }}</button>
        </form>
    </div>
</aside>

<div class="lg:pl-[264px] min-h-screen flex flex-col">
    <header class="lg:hidden sticky top-0 z-30 h-14 px-4 flex items-center gap-3 bg-mist/90 backdrop-blur-md no-print">
        <button type="button" class="btn btn-ghost btn-icon" @click="nav = true" aria-label="{{ __('Open navigation') }}">{{ icon_svg('menu') }}</button>
        <span class="font-semibold truncate">{{ $b->displayName() }}</span>
        @if ($unread)<span class="ml-auto badge badge-dark">{{ $unread }}</span>@endif
    </header>
    @if ($lapsed)
        <div class="mx-4 sm:mx-8 mt-4 card px-4 py-3 flex flex-wrap items-center gap-3 text-sm no-print">
            <span class="dot bg-caution"></span>
            <span>{{ __('Your plan has ended. Your data is safe and exportable; free-plan limits apply until you renew.') }}</span>
            <a href="{{ route('app.settings', ['tab' => 'plan']) }}" wire:navigate class="ml-auto font-semibold underline underline-offset-4">{{ __('View plan') }}</a>
        </div>
    @endif
    <main id="main" class="flex-1 px-4 sm:px-8 py-6 sm:py-8 max-w-[1280px] w-full">
        {{ $slot }}
    </main>
</div>
<x-toasts />
</body>
</html>
