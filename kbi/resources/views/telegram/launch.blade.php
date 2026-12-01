<x-layouts.telegram :title="__('KBI Shops')">
    <script>
        (function () {
            const shopBase = @js($shopBaseUrl);
            const connectUrl = @js($connectUrl);
            const tg = window.Telegram && window.Telegram.WebApp;
            const searchParams = new URLSearchParams(window.location.search);
            const hashParams = new URLSearchParams((window.location.hash || '').replace(/^#/, ''));
            const param = (tg && tg.initDataUnsafe && tg.initDataUnsafe.start_param)
                || searchParams.get('tgWebAppStartParam')
                || searchParams.get('startapp')
                || hashParams.get('tgWebAppStartParam')
                || hashParams.get('startapp')
                || '';
            window.__kbiLaunchTarget = '';
            if (param.startsWith('shop_')) {
                const slug = param.slice(5);
                if (/^[A-Za-z0-9-]+$/.test(slug)) {
                    window.__kbiLaunchTarget = shopBase + '/' + encodeURIComponent(slug) + (window.location.hash || '');
                    window.location.replace(window.__kbiLaunchTarget);
                    return;
                }
            }
            if (param === 'connect') {
                window.__kbiLaunchTarget = connectUrl + (window.location.hash || '');
                window.location.replace(window.__kbiLaunchTarget);
            }
        })();
    </script>

    <div id="tg-launch-loading" class="hidden min-h-screen grid place-items-center px-5 text-center">
        <div class="space-y-2">
            {{ icon_svg('loader-circle', 'h-6 w-6 animate-spin mx-auto text-muted') }}
            <p class="text-sm text-muted">{{ __('Opening shop…') }}</p>
        </div>
    </div>

    <div id="tg-launch-directory" class="min-h-screen bg-mist pb-10">
        <script>
            if (window.__kbiLaunchTarget) {
                document.getElementById('tg-launch-directory')?.classList.add('hidden');
                document.getElementById('tg-launch-loading')?.classList.remove('hidden');
            }
        </script>
        <header class="bg-white border-b border-line sticky top-0 z-20">
            <div class="max-w-lg mx-auto px-4 h-13 flex items-center justify-between">
                <div class="flex items-center gap-2">
                    <x-logo :size="24" />
                    <span class="font-semibold text-[15px]">{{ __('KBI Shops') }}</span>
                </div>
                <a href="{{ request()->fullUrlWithQuery(['lang' => app()->getLocale() === 'km' ? 'en' : 'km']) }}"
                   class="text-xs font-medium text-muted hover:text-ink px-2 py-1">
                    {{ app()->getLocale() === 'km' ? 'EN' : 'ខ្មែរ' }}
                </a>
            </div>
        </header>

        <main class="max-w-lg mx-auto px-4 pt-4 space-y-3">
            @if ($shops->isEmpty())
                <div class="bg-white rounded-2xl border border-line p-8 text-center">
                    <p class="text-sm text-muted">{{ __('Open a shop link or QR code to start shopping.') }}</p>
                </div>
            @else
                <div class="bg-white rounded-2xl border border-line divide-y divide-line overflow-hidden">
                    @foreach ($shops as $shop)
                        <a href="{{ route('telegram.shop', $shop->slug) }}"
                           class="flex items-center gap-3.5 p-4 hover:bg-mist/50 active:bg-mist transition-colors">
                            @if ($shop->logoUrl())
                                <img src="{{ $shop->logoUrl() }}" alt="" class="h-12 w-12 rounded-xl object-cover ring-1 ring-line shrink-0">
                            @else
                                <div class="h-12 w-12 rounded-xl bg-ink text-white grid place-items-center font-semibold shrink-0">
                                    {{ mb_strtoupper(mb_substr($shop->displayName(), 0, 1)) }}
                                </div>
                            @endif
                            <div class="min-w-0 flex-1">
                                <p class="font-semibold text-[15px] truncate">{{ $shop->displayName() }}</p>
                                @if ($shop->telegramMiniApp?->welcomeMessage() || $shop->address)
                                    <p class="text-xs text-muted truncate">{{ $shop->telegramMiniApp?->welcomeMessage() ?: $shop->address }}</p>
                                @endif
                            </div>
                            <span class="text-muted shrink-0">{{ icon_svg('chevron-right', 'h-4 w-4') }}</span>
                        </a>
                    @endforeach
                </div>
            @endif
        </main>
    </div>
</x-layouts.telegram>
