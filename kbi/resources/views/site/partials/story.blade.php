{{--
    "See it work" live product showcase — clean normal-scroll rows with calm auto-play on view.
    Each of the four live-HTML devices arrives fresh at 0%, glides into focus with subtle scroll
    parallax, auto-plays smoothly to completion once scrolled into view, and holds cleanly on the
    final state with a quiet Replay button. Reduced motion and no-JS show the finished state directly.
--}}
@php
    $steps = [
        ['qr-code', __('Digital ordering'), __('Customers order right from the table.'), __('They scan the QR code on the table, choose and send — no app to install. The order arrives with the table number.')],
        ['chef-hat', __('Kitchen'), __('The kitchen sees it instantly.'), __('New orders appear automatically — no need to refresh.')],
        ['wallet', __('Sales & finance'), __('Sales, stock and profit update on their own.'), __('Every completed order updates revenue, stock and the profit estimate. Low-stock alerts appear before you run out.')],
        ['angkor-ai', __('AI assistant'), __('Ask your business a question.'), __('Ask about your sales, stock, debts and profit. Answers use only your recorded data.')],
    ];
    $menuItems = [
        ['iced-milk-coffee', 'Iced milk coffee', 'កាហ្វេទឹកដោះគោទឹកកក', '$1.50'],
        ['green-milk-tea', 'Green milk tea', 'តែបៃតងទឹកដោះគោ', '$1.75'],
        ['latte', 'Latte', 'ឡាតេ', '$2.25'],
    ];
    $aiQuestion = 'ខែនេះខ្ញុំចំណេញប៉ុន្មាន?';
    $cartOne = trans_choice(':n item|:n items', 1, ['n' => 1]).' · $1.50';
    $cartTwo = trans_choice(':n item|:n items', 2, ['n' => 2]).' · $3.25';
    $stockLeftHtml = str_replace(':n', '<span class="siw-caution-num" data-k="stockLeft">3</span>', e(__(':n left')));
@endphp

<section id="see-it-work" class="siw scroll-mt-16" x-data="kbiSeeItWork" aria-labelledby="see-it-work-title">
    <header class="siw-head mx-auto max-w-6xl px-5 text-center" x-data x-reveal>
        <p class="siw-eyebrow">{{ __('See it work') }}</p>
        <h2 id="see-it-work-title" class="siw-title">{{ __('One order. Every part of your business.') }}</h2>
    </header>

    <div class="siw-steps mx-auto max-w-[68rem] px-5 sm:px-8" x-ref="steps">
        {{-- 01 · Phone (QR order) — text left, phone right --}}
        <div class="siw-step siw-step--text-left" data-step="0">
            <article class="siw-copy" data-copy="0">
                <p class="siw-step-meta">
                    <span class="siw-icon">{{ icon_svg($steps[0][0], 'h-[18px] w-[18px]') }}</span>
                    <span class="tabular-nums">01</span><span aria-hidden="true">·</span><span>{{ $steps[0][1] }}</span>
                </p>
                <h3 class="siw-step-title">{{ $steps[0][2] }}</h3>
                <p class="siw-step-body">{{ $steps[0][3] }}</p>
                <div class="siw-status-row">
                    <span class="siw-pill is-done" data-pill="0"
                        data-ordering="{{ __('Table 7 · ordering…') }}"
                        data-sent="{{ __('#1049 · Table 7 · $3.25') }}">
                        <span class="siw-pill-dot" aria-hidden="true"></span>
                        <span data-pill-text="0">{{ __('#1049 · Table 7 · $3.25') }}</span>
                    </span>
                </div>
                <div class="siw-playbar">
                    <div class="siw-bar" aria-hidden="true"><span data-bar="0"></span></div>
                    <button type="button" class="siw-replay" data-replay="0" aria-label="{{ __('Replay') }}: {{ $steps[0][1] }}">
                        {{ icon_svg('rotate-ccw', 'h-3.5 w-3.5') }}
                        <span>{{ __('Replay') }}</span>
                    </button>
                </div>
            </article>

            <div class="siw-visual" aria-hidden="true">
                <div class="siw-device-wrap" data-device="0">
                    <div class="siw-scale-box siw-box-phone" data-native-w="300">
                        <div class="siw-device siw-phone">
                            <div class="siw-phone-screen">
                                <span class="siw-island-pin"></span>

                                {{-- Camera viewfinder scanning Table 7 QR --}}
                                <div class="siw-cam">
                                    <div class="siw-status siw-status--dark">
                                        <span>9:41</span>
                                        <span class="siw-status-bars"><i></i><i></i><i></i></span>
                                    </div>
                                    <div class="siw-tent">
                                        <p class="siw-tent-shop">Sokha Coffee</p>
                                        <p class="siw-tent-table">Table 7 · <span lang="km">តុ ៧</span></p>
                                        <div class="siw-qr">
                                            <svg viewBox="-2 -2 29 29"><path d="M0 0h1v1h-1zM1 0h1v1h-1zM2 0h1v1h-1zM3 0h1v1h-1zM4 0h1v1h-1zM5 0h1v1h-1zM6 0h1v1h-1zM12 0h1v1h-1zM15 0h1v1h-1zM16 0h1v1h-1zM18 0h1v1h-1zM19 0h1v1h-1zM20 0h1v1h-1zM21 0h1v1h-1zM22 0h1v1h-1zM23 0h1v1h-1zM24 0h1v1h-1zM0 1h1v1h-1zM6 1h1v1h-1zM8 1h1v1h-1zM9 1h1v1h-1zM10 1h1v1h-1zM11 1h1v1h-1zM12 1h1v1h-1zM13 1h1v1h-1zM16 1h1v1h-1zM18 1h1v1h-1zM24 1h1v1h-1zM0 2h1v1h-1zM2 2h1v1h-1zM3 2h1v1h-1zM4 2h1v1h-1zM6 2h1v1h-1zM14 2h1v1h-1zM16 2h1v1h-1zM18 2h1v1h-1zM20 2h1v1h-1zM21 2h1v1h-1zM22 2h1v1h-1zM24 2h1v1h-1zM0 3h1v1h-1zM2 3h1v1h-1zM3 3h1v1h-1zM4 3h1v1h-1zM6 3h1v1h-1zM10 3h1v1h-1zM14 3h1v1h-1zM16 3h1v1h-1zM18 3h1v1h-1zM20 3h1v1h-1zM21 3h1v1h-1zM22 3h1v1h-1zM24 3h1v1h-1zM0 4h1v1h-1zM2 4h1v1h-1zM3 4h1v1h-1zM4 4h1v1h-1zM6 4h1v1h-1zM8 4h1v1h-1zM9 4h1v1h-1zM12 4h1v1h-1zM16 4h1v1h-1zM18 4h1v1h-1zM20 4h1v1h-1zM21 4h1v1h-1zM22 4h1v1h-1zM24 4h1v1h-1zM0 5h1v1h-1zM6 5h1v1h-1zM9 5h1v1h-1zM10 5h1v1h-1zM11 5h1v1h-1zM13 5h1v1h-1zM18 5h1v1h-1zM24 5h1v1h-1zM0 6h1v1h-1zM1 6h1v1h-1zM2 6h1v1h-1zM3 6h1v1h-1zM4 6h1v1h-1zM5 6h1v1h-1zM6 6h1v1h-1zM8 6h1v1h-1zM10 6h1v1h-1zM12 6h1v1h-1zM14 6h1v1h-1zM16 6h1v1h-1zM18 6h1v1h-1zM19 6h1v1h-1zM20 6h1v1h-1zM21 6h1v1h-1zM22 6h1v1h-1zM23 6h1v1h-1zM24 6h1v1h-1zM9 7h1v1h-1zM11 7h1v1h-1zM12 7h1v1h-1zM13 7h1v1h-1zM14 7h1v1h-1zM16 7h1v1h-1zM0 8h1v1h-1zM1 8h1v1h-1zM4 8h1v1h-1zM5 8h1v1h-1zM6 8h1v1h-1zM8 8h1v1h-1zM9 8h1v1h-1zM11 8h1v1h-1zM12 8h1v1h-1zM18 8h1v1h-1zM19 8h1v1h-1zM23 8h1v1h-1zM0 9h1v1h-1zM2 9h1v1h-1zM4 9h1v1h-1zM5 9h1v1h-1zM11 9h1v1h-1zM12 9h1v1h-1zM13 9h1v1h-1zM14 9h1v1h-1zM15 9h1v1h-1zM17 9h1v1h-1zM18 9h1v1h-1zM20 9h1v1h-1zM21 9h1v1h-1zM22 9h1v1h-1zM23 9h1v1h-1zM2 10h1v1h-1zM3 10h1v1h-1zM5 10h1v1h-1zM6 10h1v1h-1zM7 10h1v1h-1zM8 10h1v1h-1zM10 10h1v1h-1zM18 10h1v1h-1zM20 10h1v1h-1zM21 10h1v1h-1zM22 10h1v1h-1zM24 10h1v1h-1zM4 11h1v1h-1zM8 11h1v1h-1zM9 11h1v1h-1zM12 11h1v1h-1zM13 11h1v1h-1zM14 11h1v1h-1zM16 11h1v1h-1zM17 11h1v1h-1zM19 11h1v1h-1zM20 11h1v1h-1zM23 11h1v1h-1zM24 11h1v1h-1zM1 12h1v1h-1zM2 12h1v1h-1zM5 12h1v1h-1zM6 12h1v1h-1zM8 12h1v1h-1zM10 12h1v1h-1zM16 12h1v1h-1zM17 12h1v1h-1zM20 12h1v1h-1zM2 13h1v1h-1zM3 13h1v1h-1zM5 13h1v1h-1zM8 13h1v1h-1zM15 13h1v1h-1zM19 13h1v1h-1zM20 13h1v1h-1zM21 13h1v1h-1zM24 13h1v1h-1zM0 14h1v1h-1zM1 14h1v1h-1zM2 14h1v1h-1zM4 14h1v1h-1zM6 14h1v1h-1zM8 14h1v1h-1zM9 14h1v1h-1zM12 14h1v1h-1zM13 14h1v1h-1zM16 14h1v1h-1zM17 14h1v1h-1zM18 14h1v1h-1zM21 14h1v1h-1zM0 15h1v1h-1zM3 15h1v1h-1zM7 15h1v1h-1zM13 15h1v1h-1zM20 15h1v1h-1zM23 15h1v1h-1zM1 16h1v1h-1zM2 16h1v1h-1zM3 16h1v1h-1zM4 16h1v1h-1zM5 16h1v1h-1zM6 16h1v1h-1zM7 16h1v1h-1zM8 16h1v1h-1zM9 16h1v1h-1zM12 16h1v1h-1zM15 16h1v1h-1zM19 16h1v1h-1zM21 16h1v1h-1zM22 16h1v1h-1zM9 17h1v1h-1zM12 17h1v1h-1zM15 17h1v1h-1zM17 17h1v1h-1zM21 17h1v1h-1zM24 17h1v1h-1zM0 18h1v1h-1zM1 18h1v1h-1zM2 18h1v1h-1zM3 18h1v1h-1zM4 18h1v1h-1zM5 18h1v1h-1zM6 18h1v1h-1zM8 18h1v1h-1zM9 18h1v1h-1zM12 18h1v1h-1zM13 18h1v1h-1zM15 18h1v1h-1zM16 18h1v1h-1zM18 18h1v1h-1zM19 18h1v1h-1zM20 18h1v1h-1zM22 18h1v1h-1zM0 19h1v1h-1zM6 19h1v1h-1zM8 19h1v1h-1zM9 19h1v1h-1zM10 19h1v1h-1zM11 19h1v1h-1zM12 19h1v1h-1zM15 19h1v1h-1zM17 19h1v1h-1zM18 19h1v1h-1zM21 19h1v1h-1zM23 19h1v1h-1zM24 19h1v1h-1zM0 20h1v1h-1zM2 20h1v1h-1zM3 20h1v1h-1zM4 20h1v1h-1zM6 20h1v1h-1zM8 20h1v1h-1zM9 20h1v1h-1zM18 20h1v1h-1zM21 20h1v1h-1zM22 20h1v1h-1zM0 21h1v1h-1zM2 21h1v1h-1zM3 21h1v1h-1zM4 21h1v1h-1zM6 21h1v1h-1zM9 21h1v1h-1zM16 21h1v1h-1zM19 21h1v1h-1zM21 21h1v1h-1zM0 22h1v1h-1zM2 22h1v1h-1zM3 22h1v1h-1zM4 22h1v1h-1zM6 22h1v1h-1zM10 22h1v1h-1zM12 22h1v1h-1zM13 22h1v1h-1zM16 22h1v1h-1zM18 22h1v1h-1zM20 22h1v1h-1zM21 22h1v1h-1zM23 22h1v1h-1zM24 22h1v1h-1zM0 23h1v1h-1zM6 23h1v1h-1zM9 23h1v1h-1zM13 23h1v1h-1zM16 23h1v1h-1zM18 23h1v1h-1zM20 23h1v1h-1zM23 23h1v1h-1zM0 24h1v1h-1zM1 24h1v1h-1zM2 24h1v1h-1zM3 24h1v1h-1zM4 24h1v1h-1zM5 24h1v1h-1zM6 24h1v1h-1zM11 24h1v1h-1zM15 24h1v1h-1zM22 24h1v1h-1zM23 24h1v1h-1zM24 24h1v1h-1z" fill="#171a18"/></svg>
                                            <span class="siw-qr-corners" data-k="scanCorners"><i></i><i></i><i></i><i></i></span>
                                            <span class="siw-qr-beam" data-k="scanBeam"></span>
                                        </div>
                                        <p class="siw-tent-foot">{{ __('Powered by') }} <b>KBI</b></p>
                                    </div>
                                </div>

                                {{-- Sokha Coffee digital menu sheet (slides up) --}}
                                <div class="siw-menu" data-k="menuSheet">
                                    <div class="siw-status siw-status--light">
                                        <span>9:41</span>
                                        <span class="siw-status-bars"><i></i><i></i><i></i></span>
                                    </div>
                                    <div class="siw-menu-head">
                                        <div class="siw-menu-top">
                                            <div>
                                                <p class="siw-menu-shop">Sokha Coffee</p>
                                                <p class="siw-menu-sub">Table 7 · <span lang="km">តុ ៧</span></p>
                                            </div>
                                            <span class="siw-menu-pill">{{ __('Sample data') }}</span>
                                        </div>
                                        <div class="siw-chips">
                                            <span class="is-active">{{ __('Coffee') }}</span>
                                            <span>{{ __('Tea') }}</span>
                                            <span>{{ __('Food') }}</span>
                                        </div>
                                    </div>

                                    <div class="siw-menu-list">
                                        @foreach ($menuItems as $j => [$img, $name, $km, $price])
                                            <div class="siw-item" data-k="menuItem{{ $j }}">
                                                <img src="{{ asset('images/story/'.$img.'.webp') }}" alt="" width="54" height="54" loading="lazy" decoding="async">
                                                <div class="siw-item-info">
                                                    <p class="siw-item-name">{{ $name }}</p>
                                                    <p class="siw-item-km" lang="km">{{ $km }}</p>
                                                    <p class="siw-item-price">{{ $price }}</p>
                                                </div>
                                                <span class="siw-add" @if ($j < 2) data-k="addBtn{{ $j }}" @endif>
                                                    {{ icon_svg('plus', 'h-3.5 w-3.5') }}
                                                    @if ($j < 2)
                                                        <span class="siw-tick" data-k="tick{{ $j }}">{{ icon_svg('check', 'h-3.5 w-3.5') }}</span>
                                                    @endif
                                                </span>
                                            </div>
                                        @endforeach
                                    </div>

                                    <div class="siw-menu-foot">
                                        <div class="siw-cart" data-k="cartBar">
                                            <span class="siw-cart-sum" data-k="cartSummary" data-one="{{ $cartOne }}" data-two="{{ $cartTwo }}">{{ $cartTwo }}</span>
                                            <span class="siw-send-btn" data-k="sendBtn" data-send="{{ __('Send order') }}" data-sending="{{ __('Sending…') }}">{{ __('Send order') }}</span>
                                        </div>
                                        <div class="siw-sent" data-k="sentBar">
                                            <span class="siw-sent-icon">{{ icon_svg('check', 'h-3.5 w-3.5') }}</span>
                                            <span>{{ __('Order #1049 sent to the kitchen') }}</span>
                                        </div>
                                    </div>
                                </div>

                                <span class="siw-home-bar"></span>
                            </div>
                        </div>
                    </div>
                </div>
            </div>
        </div>

        {{-- 02 · Kitchen tablet — tablet left, text right --}}
        <div class="siw-step siw-step--text-right siw-step--wide" data-step="1">
            <article class="siw-copy" data-copy="1">
                <p class="siw-step-meta">
                    <span class="siw-icon">{{ icon_svg($steps[1][0], 'h-[18px] w-[18px]') }}</span>
                    <span class="tabular-nums">02</span><span aria-hidden="true">·</span><span>{{ $steps[1][1] }}</span>
                </p>
                <h3 class="siw-step-title">{{ $steps[1][2] }}</h3>
                <p class="siw-step-body">{{ $steps[1][3] }}</p>
                <div class="siw-status-row">
                    <span class="siw-pill is-done" data-pill="1">
                        <span class="siw-pill-dot" aria-hidden="true"></span>
                        <span>{{ __('#1049 · In the kitchen') }}</span>
                    </span>
                </div>
                <div class="siw-playbar">
                    <div class="siw-bar" aria-hidden="true"><span data-bar="1"></span></div>
                    <button type="button" class="siw-replay" data-replay="1" aria-label="{{ __('Replay') }}: {{ $steps[1][1] }}">
                        {{ icon_svg('rotate-ccw', 'h-3.5 w-3.5') }}
                        <span>{{ __('Replay') }}</span>
                    </button>
                </div>
            </article>

            <div class="siw-visual siw-visual--wide" aria-hidden="true">
                <div class="siw-device-wrap" data-device="1">
                    <div class="siw-scale-box siw-box-tablet" data-native-w="620">
                        <div class="siw-device siw-tablet">
                            <span class="siw-tablet-cam"></span>
                            <div class="siw-tablet-screen">
                                <div class="siw-kds-head">
                                    <p class="siw-kds-title">
                                        <span class="siw-kds-live"></span>
                                        <span>{{ __('Kitchen') }} · Sokha Coffee</span>
                                    </p>
                                    <span class="siw-kds-bell" data-k="bell">{{ icon_svg('bell', 'h-4 w-4') }}</span>
                                </div>

                                <div class="siw-kds-board">
                                    <div class="siw-lane">
                                        <p class="siw-lane-h"><span>{{ __('New') }}</span><span class="siw-lane-cnt" data-k="cntNew">0</span></p>
                                    </div>
                                    <div class="siw-lane">
                                        <p class="siw-lane-h"><span>{{ __('Preparing') }}</span><span class="siw-lane-cnt" data-k="cntPrep">3</span></p>
                                    </div>
                                    <div class="siw-lane">
                                        <p class="siw-lane-h"><span>{{ __('Ready') }}</span><span class="siw-lane-cnt">1</span></p>
                                    </div>

                                    {{-- Existing tickets --}}
                                    <div class="siw-ticket siw-ticket--t48" data-k="t48">
                                        <p class="siw-tk-num">#1048</p>
                                        <p class="siw-tk-where">Table 3</p>
                                        <p class="siw-tk-item">2× Latte</p>
                                        <p class="siw-tk-item">1× Lemon tea</p>
                                    </div>
                                    <div class="siw-ticket siw-ticket--t47" data-k="t47">
                                        <p class="siw-tk-num">#1047</p>
                                        <p class="siw-tk-where">{{ __('Takeaway') }}</p>
                                        <p class="siw-tk-item">1× Num pang</p>
                                    </div>
                                    <div class="siw-ticket siw-ticket--t45 is-done">
                                        <p class="siw-tk-num">#1045</p>
                                        <p class="siw-tk-where">Table 2</p>
                                        <p class="siw-tk-item">3× Green milk tea</p>
                                    </div>

                                    {{-- Live order #1049: lands in New, slides to Preparing --}}
                                    <div class="siw-ticket siw-ticket--t49 is-live" data-k="t49">
                                        <p class="siw-tk-num">
                                            <span>#1049</span>
                                            <span class="siw-tk-tag is-prep" data-k="tag49" data-new="{{ __('New') }}" data-prep="{{ __('Preparing') }}">{{ __('Preparing') }}</span>
                                        </p>
                                        <p class="siw-tk-where">Table 7</p>
                                        <p class="siw-tk-item">1× Iced milk coffee</p>
                                        <p class="siw-tk-item">1× Green milk tea</p>
                                        <span class="siw-tk-timer" data-k="timerWrap">
                                            <svg viewBox="0 0 28 28">
                                                <circle cx="14" cy="14" r="11" class="siw-tk-timer-bg" />
                                                <circle cx="14" cy="14" r="11" class="siw-tk-timer-fg" pathLength="1" data-k="timer" />
                                            </svg>
                                        </span>
                                    </div>
                                </div>
                            </div>
                        </div>
                    </div>
                </div>
            </div>
        </div>

        {{-- 03 · Laptop dashboard — text left, laptop right --}}
        <div class="siw-step siw-step--text-left siw-step--wide" data-step="2">
            <article class="siw-copy" data-copy="2">
                <p class="siw-step-meta">
                    <span class="siw-icon">{{ icon_svg($steps[2][0], 'h-[18px] w-[18px]') }}</span>
                    <span class="tabular-nums">03</span><span aria-hidden="true">·</span><span>{{ $steps[2][1] }}</span>
                </p>
                <h3 class="siw-step-title">{{ $steps[2][2] }}</h3>
                <p class="siw-step-body">{{ $steps[2][3] }}</p>
                <div class="siw-status-row">
                    <span class="siw-pill is-done" data-pill="2">
                        <span class="siw-pill-dot" aria-hidden="true"></span>
                        <span>{{ __('+$3.25 · Sales updated') }}</span>
                    </span>
                </div>
                <div class="siw-playbar">
                    <div class="siw-bar" aria-hidden="true"><span data-bar="2"></span></div>
                    <button type="button" class="siw-replay" data-replay="2" aria-label="{{ __('Replay') }}: {{ $steps[2][1] }}">
                        {{ icon_svg('rotate-ccw', 'h-3.5 w-3.5') }}
                        <span>{{ __('Replay') }}</span>
                    </button>
                </div>
            </article>

            <div class="siw-visual siw-visual--wide" aria-hidden="true">
                <div class="siw-device-wrap" data-device="2">
                    <div class="siw-scale-box siw-box-laptop" data-native-w="680">
                        <div class="siw-laptop">
                            <div class="siw-laptop-lid">
                                <span class="siw-laptop-cam"></span>
                                <div class="siw-laptop-screen">
                                    <div class="siw-dash-head">
                                        <div>
                                            <p class="siw-dash-title">{{ __('Today') }}</p>
                                            <p class="siw-dash-sub">Sokha Coffee · {{ __('Sample data') }}</p>
                                        </div>
                                        <div class="siw-dash-tabs">
                                            <span class="is-active">{{ __('Today') }}</span>
                                            <span>{{ __('7 days') }}</span>
                                            <span>{{ __('This month') }}</span>
                                        </div>
                                    </div>

                                    <div class="siw-kpis">
                                        <div class="siw-kpi">
                                            <p class="siw-kpi-label">{{ __('Sales today') }}</p>
                                            <p class="siw-kpi-val">
                                                <span data-k="sales">$190.75</span>
                                                <span class="siw-kpi-up" data-k="salesBadge">+$3.25</span>
                                            </p>
                                        </div>
                                        <div class="siw-kpi">
                                            <p class="siw-kpi-label">{{ __('Orders') }}</p>
                                            <p class="siw-kpi-val"><span data-k="orders">53</span></p>
                                        </div>
                                        <div class="siw-kpi">
                                            <p class="siw-kpi-label">{{ __('Gross profit (est.)') }}</p>
                                            <p class="siw-kpi-val"><span data-k="profit">$118.25</span></p>
                                        </div>
                                    </div>

                                    <div class="siw-dash-grid">
                                        <div class="siw-panel siw-chart-panel">
                                            <p class="siw-panel-title">{{ __('Last 14 days') }}</p>
                                            <svg class="siw-chart-svg" viewBox="-6 -10 340 164">
                                                <defs>
                                                    <linearGradient id="siwChartArea" x1="0" y1="0" x2="0" y2="1">
                                                        <stop offset="0" stop-color="#2f7d4f" stop-opacity=".22" />
                                                        <stop offset="1" stop-color="#2f7d4f" stop-opacity="0" />
                                                    </linearGradient>
                                                </defs>
                                                <line x1="0" y1="42" x2="328" y2="42" class="siw-chart-grid" />
                                                <line x1="0" y1="88" x2="328" y2="88" class="siw-chart-grid" />
                                                <line x1="0" y1="134" x2="328" y2="134" class="siw-chart-grid" />
                                                <path d="M0 122 C18 115 28 94 45 90 C63 86 74 108 92 103 C110 98 122 74 140 70 C158 66 172 78 190 67 C208 56 224 42 242 44 C260 46 276 26 293 24 C308 22 318 17 328 12 L328 144 L0 144 Z" fill="url(#siwChartArea)" data-k="chartArea" />
                                                <path d="M0 122 C18 115 28 94 45 90 C63 86 74 108 92 103 C110 98 122 74 140 70 C158 66 172 78 190 67 C208 56 224 42 242 44 C260 46 276 26 293 24 C308 22 318 17 328 12" fill="none" stroke="#2f7d4f" stroke-width="3" stroke-linecap="round" pathLength="1" class="siw-chart-line" data-k="chartLine" />
                                                <circle cx="328" cy="12" r="5" fill="#fff" stroke="#2f7d4f" stroke-width="3" class="siw-chart-dot" data-k="chartDot" />
                                            </svg>
                                        </div>

                                        <div class="siw-panel siw-stock-panel">
                                            <p class="siw-panel-title">{{ __('Low stock') }}</p>
                                            <div class="siw-stock-body">
                                                <svg class="siw-stock-ring" viewBox="0 0 68 68">
                                                    <circle cx="34" cy="34" r="27" class="siw-stock-bg" />
                                                    <circle cx="34" cy="34" r="27" class="siw-stock-fg" pathLength="1" data-k="stockRing" />
                                                </svg>
                                                <p class="siw-stock-name">Condensed milk</p>
                                                <p class="siw-stock-left">{!! $stockLeftHtml !!}</p>
                                            </div>
                                        </div>
                                    </div>
                                </div>
                            </div>
                            <div class="siw-laptop-base"><span class="siw-laptop-notch"></span></div>
                        </div>
                    </div>
                </div>
            </div>
        </div>

        {{-- 04 · Phone (AI, dark screen) — phone left, text right --}}
        <div class="siw-step siw-step--text-right" data-step="3">
            <article class="siw-copy" data-copy="3">
                <p class="siw-step-meta">
                    <span class="siw-icon">{{ icon_svg($steps[3][0], 'h-[18px] w-[18px]') }}</span>
                    <span class="tabular-nums">04</span><span aria-hidden="true">·</span><span>{{ $steps[3][1] }}</span>
                </p>
                <h3 class="siw-step-title">{{ $steps[3][2] }}</h3>
                <p class="siw-step-body">{{ $steps[3][3] }}</p>
                <div class="siw-status-row">
                    <span class="siw-pill is-done" data-pill="3">
                        <span class="siw-pill-dot" aria-hidden="true"></span>
                        <span>{{ __('Answer ready') }}</span>
                    </span>
                </div>
                <div class="siw-playbar">
                    <div class="siw-bar" aria-hidden="true"><span data-bar="3"></span></div>
                    <button type="button" class="siw-replay" data-replay="3" aria-label="{{ __('Replay') }}: {{ $steps[3][1] }}">
                        {{ icon_svg('rotate-ccw', 'h-3.5 w-3.5') }}
                        <span>{{ __('Replay') }}</span>
                    </button>
                </div>
            </article>

            <div class="siw-visual" aria-hidden="true">
                <div class="siw-device-wrap" data-device="3">
                    <div class="siw-scale-box siw-box-phone" data-native-w="300">
                        <div class="siw-device siw-phone siw-phone--dark">
                            <div class="siw-phone-screen siw-ai-screen">
                                <div class="siw-status siw-status--dark">
                                    <span>9:41</span>
                                    <span class="siw-island"></span>
                                    <span class="siw-status-bars"><i></i><i></i><i></i></span>
                                </div>

                                <div class="siw-ai-head">
                                    <x-ai-avatar :size="30" data-k="aiAvatar" />
                                    <div class="min-w-0">
                                        <p class="siw-ai-name">KBI AI</p>
                                        <p class="siw-ai-sub">Sokha Coffee · {{ __('Sample data') }}</p>
                                    </div>
                                </div>

                                <div class="siw-ai-chat">
                                    <div class="siw-ai-q" data-k="aiQuestionBubble">
                                        <span class="siw-ai-q-ghost" lang="km">{{ $aiQuestion }}</span>
                                        <span class="siw-ai-q-live" lang="km"><span data-k="aiQuestionText" data-full="{{ $aiQuestion }}">{{ $aiQuestion }}</span><span class="siw-ai-cursor" data-k="aiCursor"></span></span>
                                    </div>

                                    <div class="siw-ai-reply-slot">
                                        <div class="siw-ai-thinking" data-k="aiThinking">
                                            <i data-k="aiDot0"></i><i data-k="aiDot1"></i><i data-k="aiDot2"></i>
                                        </div>

                                        <div class="siw-ai-card" data-k="aiCard" lang="km">
                                            <p class="siw-ai-row" data-k="aiRow0"><span>ចំណូល</span><b>$4,872.50</b></p>
                                            <p class="siw-ai-row" data-k="aiRow1"><span>ថ្លៃដើមទំនិញ</span><b>−$1,851.55</b></p>
                                            <p class="siw-ai-row" data-k="aiRow2"><span>ចំណាយ</span><b>−$1,310.00</b></p>
                                            <p class="siw-ai-row siw-ai-row--net" data-k="aiRow3"><span>ចំណេញសុទ្ធ (ប៉ាន់ស្មាន)</span><b data-k="aiNet">$1,710.95</b></p>
                                        </div>
                                    </div>
                                </div>

                                <div class="siw-ai-foot">
                                    <div class="siw-ai-input">
                                        <span>{{ __('Ask about sales, stock, debts…') }}</span>
                                        <span class="siw-ai-send">{{ icon_svg('send', 'h-3.5 w-3.5') }}</span>
                                    </div>
                                    <p class="siw-ai-note" data-k="aiFootnote">{{ __('Answers use only your recorded data.') }}</p>
                                </div>

                                <span class="siw-home-bar siw-home-bar--dark"></span>
                            </div>
                        </div>
                    </div>
                </div>
            </div>
        </div>
    </div>

    <p class="siw-sample-note">{{ __('Sample data') }}</p>
</section>
