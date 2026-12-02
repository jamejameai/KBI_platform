@props(['title' => null])
@php
    $b = $currentBusiness;
    $m = $currentMembership;
    $perms = \App\Support\Permissions::for($m);
    $can = fn ($p) => in_array($p, $perms, true);
    $nav = [
        [__('Overview'), [
            ['app.dashboard', 'layout-dashboard', __('Dashboard'), $can('dashboard.view')],
            ['app.reports', 'chart-column', __('Analytics & Reports'), $can('reports.view')],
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
            ['app.menu', 'qr-code', __('Menu & Categories'), $can('menu.manage') && $b->hasCapability('menu')],
            ['app.tables', 'utensils', __('Tables'), $can('menu.manage') && $b->hasCapability('tables')],
            ['app.telegram', 'send', __('Telegram Mini App'), $can('menu.manage')],
        ]],
        [__('Money & People'), [
            ['app.customers', 'users', __('Customers'), $can('customers.view')],
            ['app.debts', 'book-open', __('Debt book'), $can('debts.manage')],
            ['app.expenses', 'wallet', __('Expenses'), $can('expenses.view')],
            ['app.team', 'user-cog', __('Staff Management'), $can('employees.manage')],
        ]],
        [__('System'), [
            ['app.settings', 'settings', __('Settings'), $can('settings.manage')],
            ['app.support', 'life-buoy', __('Help & support'), true],
        ]],
    ];
    $user = auth()->user();
    $others = $user->activeMemberships()->where('business_id', '!=', $b->id)->with('business:id,name,slug')->get();
    $lapsed = app(\App\Services\EntitlementService::class)->isLapsed($b) && $m->role === 'owner';
    $unread = $user->unreadNotifications()->count();
    $initials = collect(preg_split('/\s+/', trim($user->name ?? 'U')))
        ->filter()
        ->take(2)
        ->map(fn ($p) => mb_strtoupper(mb_substr($p, 0, 1)))
        ->implode('');
@endphp
<!DOCTYPE html>
<html lang="{{ app()->getLocale() }}">
<head>
    @include('partials.head', ['title' => $title])
    <meta name="robots" content="noindex">
    <script>
        (() => {
            try {
                const rawW = Number(localStorage.getItem('kbi.sidebar.width'));
                if (Number.isFinite(rawW) && rawW > 0) {
                    const w = Math.round(Math.min(340, Math.max(208, rawW)));
                    document.documentElement.style.setProperty('--sidebar-w', w + 'px');
                }
                const open = localStorage.getItem('kbi.sidebar.open');
                document.documentElement.dataset.sidebar = (open === '0' || open === 'false') ? 'closed' : 'open';
            } catch {}
        })();
    </script>
</head>
<body class="min-h-screen bg-[#F3F5F4] text-[#202522]" x-data="kbiPortalSidebar">
<a href="#main" class="sr-only focus:not-sr-only focus:fixed focus:top-3 focus:left-3 focus:z-50 btn btn-primary">{{ __('Skip to content') }}</a>

{{-- Mobile Backdrop --}}
<div x-show="nav" x-cloak x-transition.opacity.duration.200ms class="fixed inset-0 z-40 bg-[#202522]/45 backdrop-blur-[1px] lg:hidden" @click="nav = false" aria-hidden="true"></div>

{{-- Dark Gray Collapsible & Resizable Sidebar (#202522) with White Text & Green Active State (#168653) --}}
<aside class="portal-sidebar fixed z-50 inset-y-0 left-0 !bg-[#202522] !bg-none text-white flex flex-col !border-r !border-[#2C332F] -translate-x-full lg:translate-x-0 no-print"
       :class="nav && '!translate-x-0 shadow-2xl lg:shadow-none'" aria-label="{{ __('Workspace navigation') }}">
    {{-- Brand / Business Switcher --}}
    <div class="px-3 pt-4 pb-3 border-b border-[#2C332F] relative" x-data="{ open: false }">
        <div class="flex items-center gap-1.5">
            <button type="button" @click="open = !open" @click.outside="open = false" :aria-expanded="open"
                    class="min-w-0 flex-1 flex items-center gap-3 p-2 rounded-[12px] hover:bg-[#2A312D] transition-colors text-left cursor-pointer">
                @if ($b->logoUrl())
                    <img src="{{ $b->logoUrl() }}" alt="" class="h-9 w-9 rounded-[10px] object-cover ring-1 ring-white/10 shrink-0">
                @else
                    <span class="h-9 w-9 rounded-[10px] bg-[#168653] text-white flex items-center justify-center font-bold text-[14px] shrink-0">
                        KBI
                    </span>
                @endif
                <span class="min-w-0 flex-1">
                    <span class="block text-[14.5px] font-semibold text-white truncate">{{ $b->displayName() }}</span>
                    <span class="block text-[12px] text-[#9AA49E] truncate">{{ __(ucfirst($m->role)) }}</span>
                </span>
                {{ icon_svg('chevron-down', 'h-4 w-4 text-[#9AA49E] shrink-0') }}
            </button>
            <button type="button" @click="closeDesktop()"
                    class="hidden lg:inline-flex h-8 w-8 rounded-lg items-center justify-center text-[#9AA49E] hover:text-white hover:bg-[#2A312D] transition-colors shrink-0 cursor-pointer"
                    aria-label="{{ __('Close sidebar') }}" title="{{ __('Close sidebar') }}">
                {{ icon_svg('panel-left-close', 'h-[18px] w-[18px]') }}
            </button>
        </div>

        <div x-show="open" x-cloak x-transition.origin.top.duration.150ms
             class="mt-2 p-1.5 absolute left-4 right-4 z-20 rounded-[12px] bg-[#2A312D] border border-[#3A433E] shadow-xl">
            @foreach ($others as $o)
                <form method="POST" action="{{ route('app.switch', $o->business->slug) }}">@csrf
                    <button class="w-full text-left px-3 py-2 rounded-lg hover:bg-[#343D38] text-[13.5px] text-white transition-colors cursor-pointer">{{ $o->business->name }}</button>
                </form>
            @endforeach
            <a href="{{ route('onboarding') }}" class="flex items-center gap-2 px-3 py-2 rounded-lg hover:bg-[#343D38] text-[13.5px] text-white transition-colors">{{ icon_svg('plus', 'h-4 w-4 text-[#8FC9AA]') }} {{ __('New business') }}</a>
            <a href="{{ route('menu.show', $b->slug) }}" target="_blank" rel="noopener" class="flex items-center gap-2 px-3 py-2 rounded-lg hover:bg-[#343D38] text-[13.5px] text-white transition-colors">{{ icon_svg('store', 'h-4 w-4 text-[#8FC9AA]') }} {{ __('View public menu') }}</a>
        </div>
    </div>

    {{-- Navigation Links --}}
    <nav class="flex-1 overflow-y-auto px-3 py-4 space-y-5">
        @foreach ($nav as [$group, $items])
            @php($visible = array_filter($items, fn ($i) => $i[3]))
            @if ($visible)
                <div>
                    <p class="px-3 mb-1.5 text-[11px] font-semibold text-[#747E78] uppercase tracking-[0.08em]">{{ $group }}</p>
                    <div class="space-y-0.5">
                        @foreach ($visible as [$route, $icon, $label])
                            @php($active = request()->routeIs($route) || ($route !== 'app.dashboard' && request()->routeIs($route.'.*')))
                            <a href="{{ route($route) }}" wire:navigate
                               @click="nav = false"
                               @if ($active) aria-current="page" @endif
                               class="portal-nav-link {{ $active ? 'is-active' : '' }}">
                                {{ icon_svg($icon, 'h-[18px] w-[18px] shrink-0') }}
                                <span class="truncate">{{ $label }}</span>
                            </a>
                        @endforeach
                    </div>
                </div>
            @endif
        @endforeach
    </nav>

    {{-- Sidebar Footer --}}
    <div class="px-4 py-3 border-t border-[#2C332F] flex items-center gap-2.5">
        <span class="h-8 w-8 rounded-lg bg-[#168653]/20 border border-[#168653]/40 text-[#E5F1E9] text-[12px] font-bold flex items-center justify-center shrink-0">
            {{ $initials ?: 'U' }}
        </span>
        <span class="min-w-0 flex-1">
            <span class="block text-[13px] font-medium text-white truncate">{{ $user->name }}</span>
            <span class="block text-[11.5px] text-[#9AA49E] truncate">{{ $user->email }}</span>
        </span>
        <form method="POST" action="{{ route('logout') }}">@csrf
            <button class="h-8 w-8 rounded-lg text-[#9AA49E] hover:text-white hover:bg-[#2A312D] flex items-center justify-center transition-colors cursor-pointer"
                    aria-label="{{ __('Log out') }}" title="{{ __('Log out') }}">
                {{ icon_svg('log-out', 'h-4 w-4') }}
            </button>
        </form>
    </div>

    {{-- Desktop drag/keyboard resize handle --}}
    <div class="hidden lg:block portal-sidebar-resizer"
         role="separator"
         tabindex="0"
         aria-orientation="vertical"
         aria-label="{{ __('Resize sidebar') }}"
         aria-valuemin="208"
         aria-valuemax="340"
         :aria-valuenow="width"
         @pointerdown="startResize($event)"
         @dblclick="resetWidth()"
         @keydown="onHandleKeydown($event)"
         title="{{ __('Drag to resize sidebar') }}"></div>
</aside>

{{-- Main Content Shell --}}
<div class="portal-workspace min-h-screen flex flex-col">
    {{-- Clean Top Navigation Bar --}}
    <header class="sticky top-0 z-30 h-16 bg-white/95 backdrop-blur-md border-b border-[#E5E9E6] px-4 sm:px-8 flex items-center justify-between gap-4 no-print">
        <div class="flex items-center gap-3 flex-1 min-w-0">
            <button type="button" class="lg:hidden h-9 w-9 rounded-[10px] border border-[#E5E9E6] text-[#202522] hover:bg-[#F3F5F4] flex items-center justify-center shrink-0"
                    @click="nav = true" aria-label="{{ __('Open navigation') }}">
                {{ icon_svg('menu', 'h-5 w-5') }}
            </button>
            <div class="portal-reopen-wrap items-center">
                <button type="button" @click="openDesktop()" class="h-9 w-9 rounded-[10px] border border-[#E5E9E6] text-[#202522] hover:bg-[#F3F5F4] inline-flex items-center justify-center shrink-0 cursor-pointer"
                        aria-label="{{ __('Open sidebar') }}" title="{{ __('Open sidebar') }}">
                    {{ icon_svg('panel-left-open', 'h-[18px] w-[18px]') }}
                </button>
            </div>

            {{-- Global Search Field --}}
            <form class="relative flex-1 max-w-[380px]"
                  x-data="{ q: '' }"
                  @submit.prevent="if (q.trim()) { const url = q.trim().startsWith('#') ? '{{ route('app.orders') }}' : '{{ route('app.products') }}'; window.location.href = url + '?search=' + encodeURIComponent(q.trim()); }">
                <span class="pointer-events-none absolute inset-y-0 left-3 flex items-center text-[#747E78]">
                    {{ icon_svg('search', 'h-4 w-4') }}
                </span>
                <input type="search" x-model="q"
                       placeholder="{{ __('Search products, #orders...') }}"
                       aria-label="{{ __('Global search') }}"
                       class="w-full h-10 pl-9 pr-3.5 rounded-[11px] bg-[#F3F5F4] border border-transparent text-[13.5px] text-[#202522] placeholder:text-[#747E78] focus:bg-white focus:border-[#168653] focus:outline-none transition-colors" />
            </form>
        </div>

        <div class="flex items-center gap-2.5 shrink-0">
            <div class="hidden sm:block">
                <x-lang-switch compact />
            </div>

            {{-- Notifications --}}
            <a href="{{ $can('orders.view') ? route('app.orders') : route('app.dashboard') }}" wire:navigate
               class="relative h-10 w-10 rounded-[11px] bg-transparent text-[#202522] hover:text-[#168653] flex items-center justify-center transition-colors"
               aria-label="{{ __('Notifications') }}" title="{{ __('Notifications') }}">
                {{ icon_svg('bell', 'h-[18px] w-[18px]') }}
                @if ($unread > 0)
                    <span class="absolute -top-1 -right-1 min-w-[18px] h-[18px] px-1 rounded-full bg-[#168653] text-white text-[10.5px] font-bold flex items-center justify-center tabular-nums">
                        {{ min(99, $unread) }}
                    </span>
                @endif
            </a>

            {{-- User Profile + Role + Dropdown --}}
            <div class="relative" x-data="{ profileOpen: false }">
                <button type="button" @click="profileOpen = !profileOpen" @click.outside="profileOpen = false"
                        :aria-expanded="profileOpen"
                        class="flex items-center gap-2.5 h-10 pl-1.5 pr-2.5 rounded-[11px] border border-[#E5E9E6] bg-white hover:bg-[#F3F5F4] transition-colors cursor-pointer">
                    <span class="h-7 w-7 rounded-lg bg-[#E5F1E9] text-[#168653] text-[12px] font-bold flex items-center justify-center shrink-0">
                        {{ $initials ?: 'U' }}
                    </span>
                    <span class="hidden md:block text-left leading-tight min-w-0">
                        <span class="block text-[13px] font-semibold text-[#202522] truncate max-w-[120px]">{{ $user->name }}</span>
                        <span class="block text-[11px] text-[#747E78] truncate">{{ __(ucfirst($m->role)) }}</span>
                    </span>
                    {{ icon_svg('chevron-down', 'h-3.5 w-3.5 text-[#747E78] hidden md:block') }}
                </button>

                <div x-show="profileOpen" x-cloak x-transition.origin.top.right.duration.150ms
                     class="absolute right-0 mt-2 w-56 rounded-[14px] bg-white border border-[#E5E9E6] shadow-lg p-1.5 z-40">
                    <div class="px-3 py-2 border-b border-[#E5E9E6] mb-1">
                        <p class="text-[13px] font-semibold text-[#202522] truncate">{{ $user->name }}</p>
                        <p class="text-[11.5px] text-[#747E78] truncate">{{ $user->email }}</p>
                    </div>
                    @if ($can('settings.manage'))
                        <a href="{{ route('app.settings') }}" wire:navigate class="flex items-center gap-2.5 px-3 py-2 rounded-lg text-[13.5px] text-[#202522] hover:bg-[#F3F5F4] transition-colors">
                            {{ icon_svg('settings', 'h-4 w-4 text-[#747E78]') }} {{ __('Settings') }}
                        </a>
                    @endif
                    <a href="{{ route('menu.show', $b->slug) }}" target="_blank" rel="noopener" class="flex items-center gap-2.5 px-3 py-2 rounded-lg text-[13.5px] text-[#202522] hover:bg-[#F3F5F4] transition-colors">
                        {{ icon_svg('store', 'h-4 w-4 text-[#747E78]') }} {{ __('View public menu') }}
                    </a>
                    <div class="my-1 border-t border-[#E5E9E6]"></div>
                    <form method="POST" action="{{ route('logout') }}">@csrf
                        <button class="w-full flex items-center gap-2.5 px-3 py-2 rounded-lg text-[13.5px] text-[#202522] hover:bg-[#F3F5F4] transition-colors cursor-pointer">
                            {{ icon_svg('log-out', 'h-4 w-4 text-[#747E78]') }} {{ __('Log out') }}
                        </button>
                    </form>
                </div>
            </div>
        </div>
    </header>

    @if ($lapsed)
        <div class="mx-4 sm:mx-8 mt-4 rounded-[14px] bg-white border border-[#E5E9E6] px-4 py-3 flex flex-wrap items-center gap-3 text-sm no-print">
            <span class="h-2.5 w-2.5 rounded-full bg-[#202522]"></span>
            <span class="text-[#202522]">{{ __('Your plan has ended. Your data is safe and exportable; free-plan limits apply until you renew.') }}</span>
            <a href="{{ route('app.settings', ['tab' => 'plan']) }}" wire:navigate class="ml-auto font-semibold text-[#168653] underline underline-offset-4">{{ __('View plan') }}</a>
        </div>
    @endif

    <main id="main" class="flex-1 px-4 sm:px-8 py-6 sm:py-7 max-w-[1400px] w-full">
        {{ $slot }}
    </main>
</div>
<x-toasts />
<x-order-live-alerts :can-view="$can('orders.view')" :can-manage="$can('orders.manage')" />
</body>
</html>
