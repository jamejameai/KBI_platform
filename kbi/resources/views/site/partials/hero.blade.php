{{--
    Home hero: a Cambodian shophouse cut open like an architect's model, "your whole business in one place".
    It builds itself floor by floor cleanly, visitors can drag to turn it or click any room to step inside,
    and clicking "See it work" focuses the 3D shophouse, peels its floors apart step by step, and opens a
    clean, distraction-free project review video (closing reassembles the 3D shophouse smoothly).
    Pictures and positions come from resources/js/hero-shop (public/images/shop, resources/js/hero/hero-shop.json).
    Script: resources/js/hero. Styles: resources/css/hero.css. Without JavaScript the finished house simply shows.
--}}
@php
    $scene = json_decode(file_get_contents(resource_path('js/hero/hero-shop.json')), true);
    $default = __('Run your whole business in one place.');
    $living = $heroTitle === $default;   // a headline changed in the admin shows as written, without the changing word
    $words = [__('orders'), __('sales'), __('stock'), __('finances'), __('whole business')];
    $layers = ['base' => 0, 'street' => 120, 'ground' => 280, 'first' => 680, 'second' => 1080, 'roof' => 1460, 'ai' => 1720];
    // name, one short sentence, a small live note in the picture, when its label arrives (ms)
    $rooms = [
        'orders' => [__('Orders'), __('Guests scan, choose and order. No app needed.'), __('Table 4 · New order'), 340],
        'sales' => [__('Sales'), __('Tap, get paid, done. Every sale is saved.'), __('Paid').' · $5.00', 560],
        'stock' => [__('Stock'), __('Every sale updates your stock by itself.'), __('Rice · 8 bags in stock'), 960],
        'finance' => [__('Finance'), __('See today’s profit at a glance.'), __('Profit today').' · +$42.50', 1360],
        'ai' => ['AI', __('Ask in Khmer or English. Answers come from your own records.'), __('How much profit today?'), 1920],
    ];
    $path = fn (array $pts, bool $close = false) => 'M'.collect($pts)->map(fn ($p) => round($p[0] * 20, 1).' '.round($p[1] * 16.8, 1))->implode('L').($close ? 'Z' : '');
    $at = fn (array $p) => "left: {$p[0]}%; top: {$p[1]}%";
@endphp
<section class="hero {{ $announcement ? '' : 'hero--under-nav' }}" x-data="kbiHero" data-turns="{{ asset('images/shop/turn-') }}"
         :class="{ 'is-inside': room, 'is-breaking': review === 'breaking' || review === 'closing', 'is-review': review === 'open', 'is-reassembling': review === 'reassembling' }"
         @pointerdown="press($event)" @click="stepOut($event)" @keydown.escape.window="handleEscape()" @keydown.window="handleReviewKey($event)" aria-labelledby="hero-title">
    <script type="application/json" x-ref="scene">{!! json_encode(['frame' => $scene['frame'], 'lens' => $scene['lens'], 'turn' => $scene['turn'], 'rooms' => array_map(fn ($r) => ['focus' => $r['focus'], 'span' => $r['span'], 'tag' => $r['tag'], 'at' => $r['at']], $scene['rooms'])]) !!}</script>

    <div class="hero-text hero-copy" :inert="!!room || review !== 'idle'">
        <a href="#ask-jj" class="hero-news"><span class="hero-news-new">{{ __('New') }}</span><span>{{ __('Your AI assistant speaks Khmer and English') }}</span><span class="hero-news-arrow" aria-hidden="true">→</span></a>
        <h1 id="hero-title" class="hero-title"><span class="sr-only">{{ $heroTitle }}</span>
            @if ($living)
                <span class="hero-lines" aria-hidden="true"><span class="hero-line-text" style="--i: 0">{{ __('Run your') }}</span><span class="hero-slot" style="--i: 1">@foreach ($words as $i => $word)<span class="hero-slot-word" style="--w: {{ $i }}">{{ $word }}</span>@endforeach</span><span class="hero-line-text" style="--i: 2">{{ __('in one place.') }}</span></span>
            @else
                <span class="hero-lines" aria-hidden="true"><span class="hero-line-text is-strong" style="--i: 0">{{ $heroTitle }}</span></span>
            @endif
        </h1>
        <p class="hero-lead">{{ __('Sales, stock, orders and profit — in Khmer and English.') }}</p>
        <div class="hero-ctas">
            <a href="{{ route('register') }}" class="hero-start">
                <span class="hero-roll"><span>{{ __('Start free') }}</span><span aria-hidden="true">{{ __('Start free') }}</span></span>
                <span class="hero-start-disc" aria-hidden="true"><svg viewBox="0 0 20 20"><path d="M4 10h12M11 5l5 5-5 5"/></svg><svg viewBox="0 0 20 20"><path d="M4 10h12M11 5l5 5-5 5"/></svg></span>
            </a>
            <a href="#see-it-work" class="hero-see" x-ref="seeBtn" @click.prevent="openReview()" aria-haspopup="dialog" aria-controls="hero-review">
                <svg class="hero-see-ring" viewBox="0 0 44 44" aria-hidden="true"><circle cx="22" cy="22" r="21"/><circle class="is-drawn" cx="22" cy="22" r="21" pathLength="1"/><path d="M18.5 15.8v12.4L28.5 22z"/></svg>
                <span class="hero-see-text">{{ __('See it work') }}</span>
            </a>
        </div>
    </div>

    <div class="hero-house" x-ref="house" x-parallax @pointerenter.once="$event.pointerType === 'mouse' && reach()">
        <div class="hero-cam" x-ref="cam" style="--col: {{ $scene['rooms']['sales']['label'][0] }}%">
            @foreach ($layers as $name => $delay)
                <picture class="hero-layer hero-layer--{{ $name }}" style="--at: {{ $delay }}ms"><source media="(max-width: 959px)" srcset="{{ asset("images/shop/{$name}-960.webp") }}"><img src="{{ asset("images/shop/{$name}-1800.webp") }}" alt="" width="1800" height="1512" decoding="async" draggable="false"></picture>
            @endforeach
            <svg class="hero-thread" viewBox="0 0 2000 1680" aria-hidden="true">
                <mask id="hero-thread-mask" maskUnits="userSpaceOnUse" x="0" y="0" width="2000" height="1680">
                    @foreach ($scene['line'] as $i => $pts)
                        <path d="{{ $path($pts) }}" pathLength="1" class="{{ $i ? 'is-twig' : 'is-run' }}" style="--i: {{ $i }}"/>
                    @endforeach
                </mask>
                <image href="{{ asset('images/shop/line-1800.webp') }}" width="2000" height="1680" mask="url(#hero-thread-mask)"/>
            </svg>
            <canvas class="hero-turned" x-ref="turn" width="1280" height="1075" aria-hidden="true"></canvas>
            @foreach ($scene['rooms'] as $key => $r)
                <img class="hero-close" data-close="{{ $key }}" data-small="{{ asset("images/shop/room-{$key}-1080.webp") }}" data-large="{{ asset("images/shop/room-{$key}-1920.webp") }}" :class="{ 'is-shown': room }"
                     alt="" decoding="async" draggable="false" style="left: {{ $r['close'][0] }}%; top: {{ $r['close'][1] }}%; width: {{ $r['close'][2] }}%; height: {{ $r['close'][3] }}%">
            @endforeach

            {{-- Clickable room areas for mouse and touch; the labels below are the same actions for the keyboard. --}}
            <svg class="hero-areas" viewBox="0 0 2000 1680" aria-hidden="true">
                @foreach ($scene['rooms'] as $key => $r)
                    @if ($r['outline'])
                        <path d="{{ $path($r['outline'], true) }}" class="hero-outline" data-outline="{{ $key }}" :class="{ 'is-near': near === '{{ $key }}' && !room }"/>
                    @endif
                @endforeach
                @foreach ($scene['rooms'] as $key => $r)
                    <path d="{{ $path($r['area'], true) }}" data-room="{{ $key }}" :class="{ 'is-current': room === '{{ $key }}' }" @click="open('{{ $key }}')" @pointerenter="point('{{ $key }}', $event)" @pointerleave="near = null"/>
                @endforeach
            </svg>
            @foreach ($rooms as $key => [$name, , $note, $delay])
                @php($r = $scene['rooms'][$key])
                <button type="button" class="hero-label hero-label--{{ $key }}" data-label="{{ $key }}" :class="{ 'is-near': near === '{{ $key }}', 'is-here': room === '{{ $key }}' }" @click="open('{{ $key }}')" @pointerenter="point('{{ $key }}', $event)" @pointerleave="near = null" @focus="load('{{ $key }}')"
                        aria-label="{{ __('Look inside: :room', ['room' => $name]) }}" style="--x: {{ $r['label'][0] }}%; --y: {{ $r['label'][1] }}%; --cx: {{ $r['chip'][0] }}%; --cy: {{ $r['chip'][1] }}%; --at: {{ $delay }}ms">
                    <span class="hero-label-line" aria-hidden="true"></span><span class="hero-label-name">{{ $name }}<svg viewBox="0 0 16 16" aria-hidden="true"><path d="M8 3.5v9M3.5 8h9"/></svg></span>
                </button>
                <span class="hero-tag hero-tag--{{ $key }}" :class="{ 'is-shown': room === '{{ $key }}' }" style="{{ $at($r['tag']) }}" aria-hidden="true"><span>{{ $note }}</span></span>
            @endforeach
        </div>
    </div>
    <div class="hero-scrim" aria-hidden="true"></div>

    <div class="hero-text hero-detail" x-ref="detail" tabindex="-1" role="group" aria-label="{{ __('Inside the shop') }}" :inert="!room || review !== 'idle'" inert @keydown.left="go(-1)" @keydown.right="go(1)">
        <button type="button" class="hero-back" @click="close()"><span aria-hidden="true">←</span>{{ __('Whole shop') }}</button>
        <div class="hero-detail-stack" aria-live="polite">
            @foreach ($rooms as $key => [$name, $sentence])
                <div class="hero-detail-room" :class="{ 'is-shown': room === '{{ $key }}' }" :aria-hidden="room !== '{{ $key }}'">
                    <h2>{{ $name }}</h2>
                    <p>{{ $sentence }}</p>
                </div>
            @endforeach
        </div>
        <div class="hero-steps">
            <button type="button" @click="go(-1)" aria-label="{{ __('Previous room') }}">{{ icon_svg('chevron-left', 'h-5 w-5') }}</button>
            <button type="button" @click="go(1)" aria-label="{{ __('Next room') }}">{{ icon_svg('chevron-right', 'h-5 w-5') }}</button>
        </div>
    </div>

    <div class="hero-turn" role="group" aria-label="{{ __('Turn the shop') }}" :inert="!!room || review !== 'idle'">
        <button type="button" @click="turnBy(-11)" aria-label="{{ __('Turn left') }}">{{ icon_svg('chevron-left', 'h-4 w-4') }}</button>
        <span class="hero-turn-track" aria-hidden="true"></span>
        <button type="button" @click="turnBy(11)" aria-label="{{ __('Turn right') }}">{{ icon_svg('chevron-right', 'h-4 w-4') }}</button>
    </div>

    {{-- Clean borderless full-screen project review video (opens right after the 3D shophouse breaks apart) --}}
    <div id="hero-review" class="hero-review" role="dialog" aria-modal="true" aria-label="{{ __('See it work') }}"
         :class="{ 'is-open': review === 'open' }" :inert="review !== 'open'" inert>
        <div class="hero-review-backdrop" @click="closeReview()" aria-hidden="true"></div>
        <button type="button" class="hero-review-close" x-ref="reviewClose" @click="closeReview()" aria-label="{{ __('Close video') }}">
            {{ icon_svg('x', 'h-4 w-4') }}
            <span class="hidden sm:inline">{{ __('Close') }}</span>
        </button>
        <div class="hero-review-shell">
            <video x-ref="reviewVideo"
                   class="hero-review-video"
                   poster="{{ asset('videos/kbi-hero-poster.jpg') }}"
                   data-webm="{{ asset('videos/kbi-hero-1080.webm') }}"
                   data-mp4-large="{{ asset('videos/kbi-hero-1080.mp4') }}"
                   data-mp4-small="{{ asset('videos/kbi-hero-720.mp4') }}"
                   muted
                   playsinline
                   preload="none"
                   @click="toggleVideo()"
                   @play="videoPlaying = true; videoEnded = false"
                   @pause="videoPlaying = false"
                   @ended="videoPlaying = false; videoEnded = true">
            </video>
            <div class="hero-review-replay" x-show="videoEnded" x-cloak x-transition.opacity.duration.220ms>
                <button type="button" class="hero-review-replay-btn" @click="playVideo(true)">
                    {{ icon_svg('rotate-ccw', 'h-4 w-4') }}
                    <span>{{ __('Watch again') }}</span>
                </button>
            </div>
        </div>
    </div>
</section>
