{{--
    Scroll story. The section pins to the screen and each chapter's motion is driven by the scroll
    position, so the scene holds still until a chapter's animation has finished before moving on.
    The scene is live HTML (crisp at any size, tiny to download) drawn on an 800×800 stage that is
    scaled to fit. Without JavaScript or with reduced motion, finished states are shown.
--}}
@php
    $chapters = [
        ['qr-code', __('Digital ordering'), __('Customers order right from the table.'), __('They scan the QR code on the table, choose and send — no app to install. The order arrives with the table number.')],
        ['chef-hat', __('Kitchen'), __('The kitchen sees it instantly.'), __('New orders appear automatically — no need to refresh.')],
        ['wallet', __('Sales & finance'), __('Sales, stock and profit update on their own.'), __('Every completed order updates revenue, stock and the profit estimate. Low-stock alerts appear before you run out.')],
        ['angkor-ai', __('AI assistant'), __('Ask your business a question.'), __('Ask about your sales, stock, debts and profit. Answers use only your recorded data.')],
    ];
@endphp
<section id="story" class="story" x-data="kbiStory" :class="night && 'is-night'" aria-labelledby="story-title">
    <header class="story-head mx-auto max-w-6xl px-5 text-center" x-data x-reveal>
        <p class="story-eyebrow">{{ __('See it work') }}</p>
        <h2 id="story-title" class="story-title">{{ __('One order. Every part of your business.') }}</h2>
    </header>

    <div class="story-pin" x-ref="pin">
        <div class="story-sticky">
            {{-- Full-screen backdrop: daylight for chapters 1–3, night for the AI chapter --}}
            <div class="story-backdrop" aria-hidden="true">
                <div class="sb sb-day"></div>
                <div class="sb sb-night" data-k="night"></div>
                <div class="sb-dots">@for ($d = 0; $d < 22; $d++)<i style="--x: {{ ($d * 37) % 100 }}%; --y: {{ ($d * 53) % 100 }}%; --t: {{ 9 + ($d % 5) * 2 }}s; --dl: -{{ $d * 1.3 }}s"></i>@endfor</div>
                <div class="sb-num">@foreach ($chapters as $i => $c)<span data-k="num{{ $i }}">0{{ $i + 1 }}</span>@endforeach</div>
            </div>
            <div class="story-grid mx-auto max-w-6xl px-5">
                {{-- Chapter text --}}
                <div class="story-texts">
                    <div class="story-copy-stack" x-ref="texts">
                        @foreach ($chapters as $i => [$icon, $label, $title, $body])
                            <article class="story-copy" data-text="{{ $i }}" @if ($i) aria-hidden="true" @endif>
                                <p class="flex items-center gap-2.5 text-[14px] font-semibold text-muted">
                                    <span class="story-icon">{{ icon_svg($icon, 'h-[18px] w-[18px]') }}</span>
                                    <span class="tabular-nums">0{{ $i + 1 }}</span><span aria-hidden="true">·</span><span>{{ $label }}</span>
                                </p>
                                <h3 class="mt-4 text-[24px] sm:text-[38px] font-bold leading-[1.1] tracking-[-0.03em] text-balance">{{ $title }}</h3>
                                <p class="mt-3 text-[15px] sm:text-[17px] text-muted max-w-md">{{ $body }}</p>
                            </article>
                        @endforeach
                    </div>
                    <div class="story-progress" role="group" aria-label="{{ __('Chapters') }}">
                        @foreach ($chapters as $i => [, $label])
                            <button type="button" class="story-seg" data-seg="{{ $i }}" @click="go({{ $i }})" :aria-current="active === {{ $i }} ? 'step' : 'false'">
                                <span class="sr-only">{{ $label }}</span><span class="story-seg-bar" aria-hidden="true"><span></span></span>
                            </button>
                        @endforeach
                    </div>
                </div>

                {{-- Scene --}}
                <div class="story-stage-col">
                    <div class="story-stage" x-ref="stage" aria-hidden="true">
                        <div class="sc" x-ref="scene">

                            {{-- 1 · Ordering --}}
                            <div class="sc-ch" data-ch="0">
                                <div class="sc-card sc-tent" data-k="tent">
                                    <p class="sc-h">Sokha Coffee</p>
                                    <p class="sc-sub">Table 7 · <span lang="km">តុ ៧</span></p>
                                    <div class="sc-qr">
                                        <svg viewBox="-2 -2 29 29"><path d="M0 0h1v1h-1zM1 0h1v1h-1zM2 0h1v1h-1zM3 0h1v1h-1zM4 0h1v1h-1zM5 0h1v1h-1zM6 0h1v1h-1zM12 0h1v1h-1zM15 0h1v1h-1zM16 0h1v1h-1zM18 0h1v1h-1zM19 0h1v1h-1zM20 0h1v1h-1zM21 0h1v1h-1zM22 0h1v1h-1zM23 0h1v1h-1zM24 0h1v1h-1zM0 1h1v1h-1zM6 1h1v1h-1zM8 1h1v1h-1zM9 1h1v1h-1zM10 1h1v1h-1zM11 1h1v1h-1zM12 1h1v1h-1zM13 1h1v1h-1zM16 1h1v1h-1zM18 1h1v1h-1zM24 1h1v1h-1zM0 2h1v1h-1zM2 2h1v1h-1zM3 2h1v1h-1zM4 2h1v1h-1zM6 2h1v1h-1zM14 2h1v1h-1zM16 2h1v1h-1zM18 2h1v1h-1zM20 2h1v1h-1zM21 2h1v1h-1zM22 2h1v1h-1zM24 2h1v1h-1zM0 3h1v1h-1zM2 3h1v1h-1zM3 3h1v1h-1zM4 3h1v1h-1zM6 3h1v1h-1zM10 3h1v1h-1zM14 3h1v1h-1zM16 3h1v1h-1zM18 3h1v1h-1zM20 3h1v1h-1zM21 3h1v1h-1zM22 3h1v1h-1zM24 3h1v1h-1zM0 4h1v1h-1zM2 4h1v1h-1zM3 4h1v1h-1zM4 4h1v1h-1zM6 4h1v1h-1zM8 4h1v1h-1zM9 4h1v1h-1zM12 4h1v1h-1zM16 4h1v1h-1zM18 4h1v1h-1zM20 4h1v1h-1zM21 4h1v1h-1zM22 4h1v1h-1zM24 4h1v1h-1zM0 5h1v1h-1zM6 5h1v1h-1zM9 5h1v1h-1zM10 5h1v1h-1zM11 5h1v1h-1zM13 5h1v1h-1zM18 5h1v1h-1zM24 5h1v1h-1zM0 6h1v1h-1zM1 6h1v1h-1zM2 6h1v1h-1zM3 6h1v1h-1zM4 6h1v1h-1zM5 6h1v1h-1zM6 6h1v1h-1zM8 6h1v1h-1zM10 6h1v1h-1zM12 6h1v1h-1zM14 6h1v1h-1zM16 6h1v1h-1zM18 6h1v1h-1zM19 6h1v1h-1zM20 6h1v1h-1zM21 6h1v1h-1zM22 6h1v1h-1zM23 6h1v1h-1zM24 6h1v1h-1zM9 7h1v1h-1zM11 7h1v1h-1zM12 7h1v1h-1zM13 7h1v1h-1zM14 7h1v1h-1zM16 7h1v1h-1zM0 8h1v1h-1zM1 8h1v1h-1zM4 8h1v1h-1zM5 8h1v1h-1zM6 8h1v1h-1zM8 8h1v1h-1zM9 8h1v1h-1zM11 8h1v1h-1zM12 8h1v1h-1zM18 8h1v1h-1zM19 8h1v1h-1zM23 8h1v1h-1zM0 9h1v1h-1zM2 9h1v1h-1zM4 9h1v1h-1zM5 9h1v1h-1zM11 9h1v1h-1zM12 9h1v1h-1zM13 9h1v1h-1zM14 9h1v1h-1zM15 9h1v1h-1zM17 9h1v1h-1zM18 9h1v1h-1zM20 9h1v1h-1zM21 9h1v1h-1zM22 9h1v1h-1zM23 9h1v1h-1zM2 10h1v1h-1zM3 10h1v1h-1zM5 10h1v1h-1zM6 10h1v1h-1zM7 10h1v1h-1zM8 10h1v1h-1zM10 10h1v1h-1zM18 10h1v1h-1zM20 10h1v1h-1zM21 10h1v1h-1zM22 10h1v1h-1zM24 10h1v1h-1zM4 11h1v1h-1zM8 11h1v1h-1zM9 11h1v1h-1zM12 11h1v1h-1zM13 11h1v1h-1zM14 11h1v1h-1zM16 11h1v1h-1zM17 11h1v1h-1zM19 11h1v1h-1zM20 11h1v1h-1zM23 11h1v1h-1zM24 11h1v1h-1zM1 12h1v1h-1zM2 12h1v1h-1zM5 12h1v1h-1zM6 12h1v1h-1zM8 12h1v1h-1zM10 12h1v1h-1zM16 12h1v1h-1zM17 12h1v1h-1zM20 12h1v1h-1zM2 13h1v1h-1zM3 13h1v1h-1zM5 13h1v1h-1zM8 13h1v1h-1zM15 13h1v1h-1zM19 13h1v1h-1zM20 13h1v1h-1zM21 13h1v1h-1zM24 13h1v1h-1zM0 14h1v1h-1zM1 14h1v1h-1zM2 14h1v1h-1zM4 14h1v1h-1zM6 14h1v1h-1zM8 14h1v1h-1zM9 14h1v1h-1zM12 14h1v1h-1zM13 14h1v1h-1zM16 14h1v1h-1zM17 14h1v1h-1zM18 14h1v1h-1zM21 14h1v1h-1zM0 15h1v1h-1zM3 15h1v1h-1zM7 15h1v1h-1zM13 15h1v1h-1zM20 15h1v1h-1zM23 15h1v1h-1zM1 16h1v1h-1zM2 16h1v1h-1zM3 16h1v1h-1zM4 16h1v1h-1zM5 16h1v1h-1zM6 16h1v1h-1zM7 16h1v1h-1zM8 16h1v1h-1zM9 16h1v1h-1zM12 16h1v1h-1zM15 16h1v1h-1zM19 16h1v1h-1zM21 16h1v1h-1zM22 16h1v1h-1zM9 17h1v1h-1zM12 17h1v1h-1zM15 17h1v1h-1zM17 17h1v1h-1zM21 17h1v1h-1zM24 17h1v1h-1zM0 18h1v1h-1zM1 18h1v1h-1zM2 18h1v1h-1zM3 18h1v1h-1zM4 18h1v1h-1zM5 18h1v1h-1zM6 18h1v1h-1zM8 18h1v1h-1zM9 18h1v1h-1zM12 18h1v1h-1zM13 18h1v1h-1zM15 18h1v1h-1zM16 18h1v1h-1zM18 18h1v1h-1zM19 18h1v1h-1zM20 18h1v1h-1zM22 18h1v1h-1zM0 19h1v1h-1zM6 19h1v1h-1zM8 19h1v1h-1zM9 19h1v1h-1zM10 19h1v1h-1zM11 19h1v1h-1zM12 19h1v1h-1zM15 19h1v1h-1zM17 19h1v1h-1zM18 19h1v1h-1zM21 19h1v1h-1zM23 19h1v1h-1zM24 19h1v1h-1zM0 20h1v1h-1zM2 20h1v1h-1zM3 20h1v1h-1zM4 20h1v1h-1zM6 20h1v1h-1zM8 20h1v1h-1zM9 20h1v1h-1zM18 20h1v1h-1zM21 20h1v1h-1zM22 20h1v1h-1zM0 21h1v1h-1zM2 21h1v1h-1zM3 21h1v1h-1zM4 21h1v1h-1zM6 21h1v1h-1zM9 21h1v1h-1zM16 21h1v1h-1zM19 21h1v1h-1zM21 21h1v1h-1zM0 22h1v1h-1zM2 22h1v1h-1zM3 22h1v1h-1zM4 22h1v1h-1zM6 22h1v1h-1zM10 22h1v1h-1zM12 22h1v1h-1zM13 22h1v1h-1zM16 22h1v1h-1zM18 22h1v1h-1zM20 22h1v1h-1zM21 22h1v1h-1zM23 22h1v1h-1zM24 22h1v1h-1zM0 23h1v1h-1zM6 23h1v1h-1zM9 23h1v1h-1zM13 23h1v1h-1zM16 23h1v1h-1zM18 23h1v1h-1zM20 23h1v1h-1zM23 23h1v1h-1zM0 24h1v1h-1zM1 24h1v1h-1zM2 24h1v1h-1zM3 24h1v1h-1zM4 24h1v1h-1zM5 24h1v1h-1zM6 24h1v1h-1zM11 24h1v1h-1zM15 24h1v1h-1zM22 24h1v1h-1zM23 24h1v1h-1zM24 24h1v1h-1z" fill="#171a18"/></svg>
                                        <span class="sc-qr-corners" data-k="qrglow"><i></i><i></i><i></i><i></i></span>
                                        <span class="sc-scan" data-k="scan"></span>
                                    </div>
                                    <p class="sc-powered">{{ __('Powered by') }} <b>KBI</b></p>
                                </div>
                                @foreach ([['iced-milk-coffee', 'Iced milk coffee', 'កាហ្វេទឹកដោះគោទឹកកក', '$1.50'], ['green-milk-tea', 'Green milk tea', 'តែបៃតងទឹកដោះគោ', '$1.75'], ['latte', 'Latte', 'ឡាតេ', '$2.25']] as $j => [$img, $name, $km, $price])
                                    <div class="sc-card sc-prod" data-k="prod{{ $j }}" style="top: {{ 196 + $j * 142 }}px">
                                        <img src="{{ asset('images/story/'.$img.'.webp') }}" alt="" width="96" height="96" loading="lazy" decoding="async">
                                        <div class="min-w-0"><p class="sc-name">{{ $name }}</p><p class="sc-km" lang="km">{{ $km }}</p><p class="sc-price">{{ $price }}</p></div>
                                        <span class="sc-add"><span class="sc-plus">+</span><span class="sc-tick" data-k="tick{{ $j }}">✓</span></span>
                                    </div>
                                @endforeach
                            </div>

                            {{-- Shared: the order travels from the table to the kitchen --}}
                            <div class="sc-pill" data-k="pill"><span class="sc-pill-dot"></span>#1049 · Table 7 · $3.25 <span class="sc-pill-ok">✓</span></div>

                            {{-- 2 · Kitchen --}}
                            <div class="sc-ch" data-ch="1">
                                @foreach ([['New', 'cntNew', '0'], ['Preparing', 'cntPrep', '2'], ['Ready', 'cntReady', '1']] as $l => [$lane, $k, $n])
                                    <div class="sc-lane" data-k="lane{{ $l }}" style="left: {{ 40 + $l * 245 }}px">
                                        <p class="sc-lane-h"><span>{{ __($lane) }}</span><span class="sc-count" data-k="{{ $k }}">{{ $n }}</span></p>
                                    </div>
                                @endforeach
                                <span class="sc-bell" data-k="bell">{{ icon_svg('bell', 'h-7 w-7') }}</span>
                                <div class="sc-ticket" data-k="t48" style="left: 297px; top: 236px"><p class="sc-tn">#1048</p><p class="sc-tw">Table 3</p><p class="sc-ti">2× Latte</p><p class="sc-ti">1× Lemon tea</p></div>
                                <div class="sc-ticket" data-k="t47" style="left: 297px; top: 412px"><p class="sc-tn">#1047</p><p class="sc-tw">Takeaway</p><p class="sc-ti">1× Num pang</p></div>
                                <div class="sc-ticket is-done" style="left: 542px; top: 236px"><p class="sc-tn">#1045</p><p class="sc-tw">Table 2</p><p class="sc-ti">3× Green milk tea</p></div>
                                <div class="sc-ticket is-new" data-k="t49" style="left: 52px; top: 236px">
                                    <p class="sc-tn">#1049 <span class="sc-tag" data-k="tag49" data-new="{{ __('New') }}" data-prep="{{ __('Preparing') }}">{{ __('New') }}</span></p><p class="sc-tw">Table 7</p><p class="sc-ti">1× Iced milk coffee</p><p class="sc-ti">1× Green milk tea</p>
                                    <span class="sc-timer"><svg viewBox="0 0 36 36"><circle cx="18" cy="18" r="15" class="sc-timer-bg"/><circle cx="18" cy="18" r="15" class="sc-timer-fg" pathLength="1" data-k="timer"/></svg></span>
                                </div>
                            </div>

                            {{-- 3 · Sales & finance --}}
                            <div class="sc-ch" data-ch="2">
                                <div class="sc-card sc-big" data-k="big">
                                    <p class="sc-label">{{ __('Sales today') }}</p>
                                    <p class="sc-value"><span data-k="sales">$190.75</span><span class="sc-up" data-k="up">+$3.25</span></p>
                                </div>
                                <div class="sc-card sc-chart" data-k="chart">
                                    <p class="sc-label">{{ __('Last 14 days') }}</p>
                                    <svg viewBox="-10 -14 520 180" preserveAspectRatio="none">
                                        <defs><linearGradient id="scArea" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#5fbf7f" stop-opacity=".35"/><stop offset="1" stop-color="#5fbf7f" stop-opacity="0"/></linearGradient></defs>
                                        <path d="M0.0 130.9 C6.4 125.0 25.6 98.2 38.5 95.5 C51.3 92.7 64.1 117.3 76.9 114.5 C89.7 111.8 102.6 83.6 115.4 79.1 C128.2 74.5 141.0 91.4 153.8 87.3 C166.7 83.2 179.5 58.2 192.3 54.5 C205.1 50.9 217.9 57.3 230.8 65.5 C243.6 73.6 256.4 102.3 269.2 103.6 C282.1 105.0 294.9 83.6 307.7 73.6 C320.5 63.6 333.3 46.4 346.2 43.6 C359.0 40.9 371.8 60.0 384.6 57.3 C397.4 54.5 410.3 30.9 423.1 27.3 C435.9 23.6 448.7 37.3 461.5 35.5 C474.4 33.6 493.6 19.5 500.0 16.4 L500 150 L0 150Z" fill="url(#scArea)" data-k="area"/>
                                        <path d="M0.0 130.9 C6.4 125.0 25.6 98.2 38.5 95.5 C51.3 92.7 64.1 117.3 76.9 114.5 C89.7 111.8 102.6 83.6 115.4 79.1 C128.2 74.5 141.0 91.4 153.8 87.3 C166.7 83.2 179.5 58.2 192.3 54.5 C205.1 50.9 217.9 57.3 230.8 65.5 C243.6 73.6 256.4 102.3 269.2 103.6 C282.1 105.0 294.9 83.6 307.7 73.6 C320.5 63.6 333.3 46.4 346.2 43.6 C359.0 40.9 371.8 60.0 384.6 57.3 C397.4 54.5 410.3 30.9 423.1 27.3 C435.9 23.6 448.7 37.3 461.5 35.5 C474.4 33.6 493.6 19.5 500.0 16.4" fill="none" stroke="#2f7d4f" stroke-width="4" stroke-linecap="round" pathLength="1" data-k="line"/>
                                        <circle cx="500" cy="16.4" r="8" fill="#fff" stroke="#2f7d4f" stroke-width="4" data-k="last"/>
                                    </svg>
                                </div>
                                <div class="sc-card sc-mini" data-k="mini0" style="left: 110px">
                                    <p class="sc-label">{{ __('Gross profit (est.)') }}</p>
                                    <p class="sc-mv" data-k="profit">$118.25</p>
                                </div>
                                <div class="sc-card sc-mini" data-k="mini1" style="left: 390px">
                                    <svg class="sc-ring" viewBox="0 0 44 44"><circle cx="22" cy="22" r="18" class="sc-ring-bg"/><circle cx="22" cy="22" r="18" class="sc-ring-fg" pathLength="1" data-k="ring"/></svg>
                                    <div><p class="sc-label">{{ __('Low stock') }}</p><p class="sc-mv">Condensed milk · <span class="text-caution" data-k="left">3</span></p></div>
                                </div>
                            </div>

                            {{-- 4 · AI assistant --}}
                            <div class="sc-ch" data-ch="3">
                                <div class="sc-ai" data-k="avatar">
                                    <span class="sc-ai-ring"></span><span class="sc-ai-ring" style="animation-delay: -1.6s"></span>
                                    <x-ai-avatar :size="132" data-k="avatarSvg" />
                                </div>
                                <div class="sc-q" data-k="q"><span lang="km" data-k="qText">ខែនេះខ្ញុំចំណេញប៉ុន្មាន?</span></div>
                                <div class="sc-card sc-answer" data-k="answer" lang="km">
                                    @foreach ([['ចំណូល', '$4,872.50'], ['ថ្លៃដើមទំនិញដែលបានលក់', '−$1,851.55'], ['ចំណាយ', '−$1,310.00']] as $r => [$k, $v])
                                        <p class="sc-row" data-k="row{{ $r }}"><span>{{ $k }}</span><b>{{ $v }}</b></p>
                                    @endforeach
                                    <p class="sc-row sc-net" data-k="row3"><span>ចំណេញសុទ្ធ (ប៉ាន់ស្មាន)</span><b data-k="net">$1,710.95</b></p>
                                </div>
                            </div>
                        </div>
                    </div>
                    <p class="story-note">{{ __('Sample data') }}</p>
                </div>
            </div>
        </div>
    </div>
</section>
