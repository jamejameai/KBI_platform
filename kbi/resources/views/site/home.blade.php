@php
    $t = fn (string $key, string $field, string $fallback) => ($cms[$key] ?? null)?->{$field}() ?: $fallback;
@endphp
<x-layouts.site :title="__('Run your whole business in one place')" :description="__('KBI connects sales, inventory, digital menu ordering, finance and an AI assistant for Cambodian businesses — in Khmer and English.')">

    @if ($announcement)
        <div class="bg-mist text-center text-[14px] py-2.5 px-4"><span class="font-medium">{{ loc($announcement, 'title') }}</span> <span class="text-muted">{{ \Illuminate\Support\Str::limit(loc($announcement, 'body'), 120) }}</span></div>
    @endif

    {{--
        Hero: a 3D Angkor Wat (three.js, resources/js/angkor) opens directly on the finished sunrise
        temple behind a centred headline (no GPU-heavy build-up). Still image without JS or WebGL.
    --}}
    @php
        $heroTitle = $t('hero', 'title', __('Run your whole business in one place.'));
        $after = 120 + count(preg_split('/\s+/u', trim($heroTitle))) * 70;
        $poster = '<picture class="hero-poster"><source media="(max-aspect-ratio: 3/4)" srcset="'.asset('images/hero/angkor-tall.webp').'" type="image/webp">'
            .'<img src="'.asset('images/hero/angkor-wide.webp').'" alt="" width="1920" height="1080" decoding="async"></picture>';
    @endphp
    <section class="hero {{ $announcement ? '' : 'hero--under-nav' }}" x-data="kbiAngkor" x-parallax aria-labelledby="hero-title">
        <div class="hero-stage" x-ref="stage" aria-hidden="true">
            <template x-ref="poster">{!! $poster !!}</template>
            <noscript>{!! $poster !!}</noscript>
        </div>

        <div class="hero-copy" x-ref="copy">
            <a href="#ask-jj" class="hero-announce hero-rise" style="--d: 0">
                <x-ai-avatar :size="26" />
                <span class="hero-announce-new">{{ __('New') }}</span><span class="hero-announce-dot" aria-hidden="true"></span>
                <span class="hero-announce-text">{{ __('Your AI assistant speaks Khmer and English') }}</span>
                <span class="hero-announce-arrow" aria-hidden="true">→</span>
            </a>
            <h1 id="hero-title" class="hero-title"><span class="sr-only">{{ $heroTitle }}</span><x-hero-words :text="$heroTitle" /></h1>
            <p class="hero-lead"><span class="hero-rise" style="--d: {{ $after + 140 }}">{{ __('Sales, stock, orders and profit — in Khmer and English.') }}</span></p>
            <div class="hero-ctas" x-ref="ctas">
                <a href="{{ route('register') }}" class="btn btn-primary btn-lg hero-rise group" style="--d: {{ $after + 240 }}">{{ __('Start free') }} <span class="hero-cta-arrow" aria-hidden="true">→</span></a>
                <a href="#see-it-work" class="btn btn-glass btn-lg hero-rise group" style="--d: {{ $after + 300 }}">{{ __('See it work') }} <span class="hero-cta-arrow-down" aria-hidden="true">↓</span></a>
            </div>
        </div>

        <p class="hero-hint" x-ref="hint" aria-hidden="true">{{ icon_svg('move-horizontal', 'h-4 w-4') }}<span>{{ __('Drag to look around') }}</span></p>
    </section>

    @include('site.partials.story')

    {{-- One platform --}}
    <section class="mx-auto max-w-6xl px-5 py-20" aria-labelledby="platform-title">
        <div class="max-w-2xl" x-data x-reveal>
            <p class="eyebrow">{{ __('One platform') }}</p>
            <h2 id="platform-title" class="mt-3 text-[32px] sm:text-[44px] font-bold leading-tight tracking-tight">{{ $t('overview', 'title', __('Everything connected. Nothing entered twice.')) }}</h2>
            <p class="mt-4 text-lg text-muted">{{ $t('overview', 'body', __('A sale on the POS, a QR order from table 4 and an online order all land in the same place — stock, cash and profit update on their own.')) }}</p>
        </div>
        <div class="mt-12 grid sm:grid-cols-2 lg:grid-cols-5 gap-x-8 gap-y-10">
            @foreach ([
                ['store', 'feature_ops', __('Daily operations'), __('Point of sale, orders, kitchen screen, cash drawer and team roles.')],
                ['wallet', 'feature_finance', __('Sales & finance'), __('Revenue, expenses, profit estimates, cash flow and a customer debt book.')],
                ['boxes', 'feature_inventory', __('Inventory'), __('Stock by branch, purchases, transfers and low-stock alerts — every change recorded.')],
                ['qr-code', 'feature_ordering', __('Digital ordering'), __('QR menus per table and an online store. Customers order without an app.')],
                ['angkor-ai', 'feature_ai', __('AI intelligence'), __('Ask in Khmer or English. Answers come from your real records — never made up.')],
            ] as $i => [$icon, $key, $title, $text])
                <div x-data x-reveal style="transition-delay: {{ $i * 60 }}ms">
                    <span class="text-ink">{{ icon_svg($icon, 'h-6 w-6') }}</span>
                    <h3 class="mt-4 font-semibold">{{ $t($key, 'title', $title) }}</h3>
                    <p class="mt-1.5 text-[15px] text-muted">{{ $t($key, 'body', $text) }}</p>
                </div>
            @endforeach
        </div>
    </section>

    {{-- Ask JJ · ជេជេ: KBI's AI as a talking advisor. Answers come from the server over sample data only. --}}
    <section id="ask-jj" class="mx-auto max-w-6xl px-5 py-20 scroll-mt-16" aria-labelledby="jj-title">
        <div class="text-center max-w-2xl mx-auto" x-data x-reveal>
            <p class="eyebrow">{{ __('KBI AI') }}</p>
            <h2 id="jj-title" class="mt-3 text-[32px] sm:text-[44px] font-bold leading-[1.08] tracking-tight">{{ __('Ask JJ about your business.') }}</h2>
            <p class="mt-3 text-lg text-muted">{{ __('In Khmer or English. It answers from the shop’s own records.') }}</p>
        </div>
        <livewire:site.ai-demo />
    </section>

    {{-- Interactive demos --}}
    <section id="demo" class="bg-mist py-20 scroll-mt-16" aria-labelledby="demo-title" x-data="{ tab: 'ledger' }">
        <div class="mx-auto max-w-6xl px-5">
            <div class="text-center max-w-2xl mx-auto" x-data x-reveal>
                <p class="eyebrow">{{ __('Try it') }}</p>
                <h2 id="demo-title" class="mt-3 text-[32px] sm:text-[44px] font-bold tracking-tight">{{ __('See KBI work — right here.') }}</h2>
                <p class="mt-3 text-muted">{{ __('Every demo below uses clearly labelled sample data.') }}</p>
            </div>
            <div class="mt-8 flex justify-center">
                <div class="segmented bg-white" role="tablist" aria-label="{{ __('Demos') }}">
                    @foreach (['ledger' => __('Ledger'), 'menu' => __('Digital menu'), 'dash' => __('Dashboard')] as $k => $label)
                        <button type="button" role="tab" @click="tab = '{{ $k }}'" :aria-selected="tab === '{{ $k }}'">{{ $label }}</button>
                    @endforeach
                </div>
            </div>
            <div class="mt-8 max-w-3xl mx-auto">
                {{-- Interactive ledger (client-side sample) --}}
                <div x-show="tab === 'ledger'" x-transition.opacity.duration.200ms
                     x-data="{ rows: [{t:'sale',d:'Coffee sales',a:125.5},{t:'expense',d:'Milk & sugar',a:18},{t:'sale',d:'Num pang',a:62},{t:'expense',d:'Electricity',a:6}], kind: 'sale', desc: '', amt: '',
                               get inn() { return this.rows.filter(r => r.t==='sale').reduce((s,r)=>s+r.a,0) }, get out() { return this.rows.filter(r => r.t==='expense').reduce((s,r)=>s+r.a,0) },
                               add() { const a = parseFloat(this.amt); if (!this.desc || !(a > 0)) return; this.rows.unshift({t:this.kind,d:this.desc,a:Math.round(a*100)/100}); this.desc=''; this.amt=''; },
                               f(n) { return (n < 0 ? '−$' : '$') + Math.abs(n).toFixed(2) } }">
                    <div class="card overflow-hidden">
                        <div class="flex items-center justify-between px-5 py-3.5 border-b border-line"><p class="font-semibold">{{ __('Today’s ledger') }}</p><span class="badge">{{ __('Sample data') }}</span></div>
                        <div class="grid grid-cols-3 text-center border-b border-line">
                            <div class="py-4"><p class="text-[12.5px] text-muted">{{ __('Money in') }}</p><p class="text-xl font-bold tabular-nums text-positive" x-text="f(inn)"></p></div>
                            <div class="py-4 border-x border-line"><p class="text-[12.5px] text-muted">{{ __('Money out') }}</p><p class="text-xl font-bold tabular-nums" x-text="f(out)"></p></div>
                            <div class="py-4"><p class="text-[12.5px] text-muted">{{ __('Difference') }}</p><p class="text-xl font-bold tabular-nums" :class="inn-out < 0 && 'text-negative'" x-text="f(inn-out)"></p></div>
                        </div>
                        <form class="p-4 flex flex-col sm:flex-row gap-2" @submit.prevent="add()">
                            <div class="segmented shrink-0"><button type="button" @click="kind='sale'" :aria-selected="kind==='sale'">{{ __('Sale') }}</button><button type="button" @click="kind='expense'" :aria-selected="kind==='expense'">{{ __('Expense') }}</button></div>
                            <input x-model="desc" class="input" placeholder="{{ __('Description') }}" aria-label="{{ __('Description') }}">
                            <input x-model="amt" class="input sm:w-32 tabular-nums" inputmode="decimal" placeholder="$0.00" aria-label="{{ __('Amount') }}">
                            <button class="btn btn-primary">{{ __('Add') }}</button>
                        </form>
                        <ul class="divide-hair max-h-64 overflow-y-auto">
                            <template x-for="(r, i) in rows" :key="i + r.d"><li class="px-5 py-3 flex justify-between text-[15px]"><span x-text="r.d"></span>
                                <span class="tabular-nums font-medium" :class="r.t==='sale' ? 'text-positive' : ''" x-text="(r.t==='sale' ? '+' : '−') + f(r.a)"></span></li></template>
                        </ul>
                    </div>
                    <p class="mt-3 text-center text-[13px] text-muted">{{ __('In KBI, sales are recorded automatically from orders — this sample lets you try the idea.') }}</p>
                </div>

                {{-- Menu preview --}}
                <div x-show="tab === 'menu'" x-cloak x-transition.opacity.duration.200ms class="flex justify-center">
                    <div class="w-[300px] rounded-[40px] bg-ink p-2.5 shadow-[var(--shadow-pop)]">
                        <div class="rounded-[32px] bg-mist overflow-hidden h-[560px] flex flex-col">
                            <div class="bg-white px-4 pt-6 pb-3"><p class="font-bold">Sokha Coffee</p><p class="text-[12px] text-muted">{{ __('Table :t', ['t' => 4]) }} · {{ __('Sample data') }}</p>
                                <div class="mt-3 flex gap-1.5">@foreach ([__('Coffee'), __('Tea'), __('Food')] as $i => $c)<span class="h-7 px-3 rounded-full text-[12px] grid place-items-center {{ $i ? 'bg-mist' : 'bg-ink text-white' }}">{{ $c }}</span>@endforeach</div></div>
                            <div class="p-3 space-y-2 flex-1 overflow-hidden">
                                @foreach ([['Iced milk coffee', 'កាហ្វេទឹកដោះគោទឹកកក', '$1.50', 'iced-milk-coffee'], ['Green milk tea', 'តែបៃតងទឹកដោះគោ', '$1.75', 'green-milk-tea'], ['Num pang', 'នំបុ័ងសាច់', '$2.50', 'num-pang'], ['Latte', 'ឡាតេ', '$2.25', 'latte']] as [$n, $k, $p, $img])
                                    <div class="card p-2.5 flex gap-3 items-center"><div class="flex-1"><p class="text-[13px] font-semibold">{{ $n }}</p><p class="text-[11px] text-muted" lang="km">{{ $k }}</p><p class="text-[13px] font-semibold mt-1">{{ $p }}</p></div>
                                        <img src="{{ asset('images/demo/'.$img.'.webp') }}" alt="" loading="lazy" width="56" height="56" class="h-14 w-14 rounded-lg object-cover bg-mist"></div>
                                @endforeach
                            </div>
                            <div class="p-3"><div class="h-11 rounded-2xl bg-ink text-white text-[13px] font-semibold flex items-center justify-between px-4"><span>2 · {{ __('View order') }}</span><span>$3.25</span></div></div>
                        </div>
                    </div>
                </div>

                {{-- Dashboard preview --}}
                <div x-show="tab === 'dash'" x-cloak x-transition.opacity.duration.200ms>
                    <div class="card card-pad">
                        <div class="flex items-center justify-between"><p class="font-semibold">{{ __('This month') }}</p><span class="badge">{{ __('Sample data') }}</span></div>
                        <dl class="mt-4 divide-hair text-[15px]">
                            @foreach ([[__('Revenue'), '$4,872.50'], [__('Cost of goods sold'), '−$1,851.55'], [__('Gross profit (est.)'), '$3,020.95', true], [__('Expenses'), '−$1,310.00'], [__('Net profit (est.)'), '$1,710.95', true]] as $row)
                                <div class="flex justify-between py-2.5 {{ ($row[2] ?? false) ? 'font-semibold' : '' }}"><dt>{{ $row[0] }}</dt><dd class="tabular-nums">{{ $row[1] }}</dd></div>
                            @endforeach
                        </dl>
                        <p class="hint">{{ __('Profit is always labelled as an estimate based on recorded costs and expenses.') }}</p>
                    </div>
                </div>
            </div>
        </div>
    </section>

    {{--
        Solutions: each business type plays a small live scene once its card slides in (sample data).
        "All solutions" opens an in-page panel (resources/js/solutions): every business type plays in turn and
        the tools KBI switches on for it slide on. Without JavaScript the panel simply shows open.
    --}}
    @php
        $capabilities = config('kbi.capabilities');
        $firstType = $types->first();
    @endphp
    <section class="mx-auto max-w-6xl px-5 py-24" aria-labelledby="sol-title" x-data="kbiSolutions">
        <div class="flex flex-col sm:flex-row sm:items-end justify-between gap-4" x-data x-reveal>
            <div class="max-w-xl"><p class="eyebrow">{{ __('Solutions') }}</p><h2 id="sol-title" class="mt-3 text-[32px] sm:text-[44px] font-bold leading-[1.08] tracking-tight">{{ __('Built for how your business works.') }}</h2></div>
            <button type="button" class="sol-toggle" aria-expanded="false" aria-controls="all-solutions">
                <span>{{ __('All solutions') }}</span><span class="sol-toggle-icon" aria-hidden="true">{{ icon_svg('chevron-down', 'h-[18px] w-[18px]') }}</span>
            </button>
        </div>

        @if ($firstType)
            <div id="all-solutions" class="sol-drawer" role="region" aria-labelledby="sol-title">
                <div class="sol-drawer-inner">
                    <div class="sol-panel">
                        <p class="sol-intro">{{ __('Choose your business type and KBI turns on the tools you need — and hides the ones you do not.') }}</p>
                        <div class="sol-types" role="tablist" aria-label="{{ __('Business types') }}" aria-orientation="vertical">
                            @foreach ($types as $i => $type)
                                <button type="button" role="tab" class="sol-type" id="sol-tab-{{ $type->key }}" data-key="{{ $type->key }}" data-name="{{ loc($type) }}"
                                        data-caps="{{ json_encode(array_values($type->capabilities ?? [])) }}" aria-controls="sol-setup"
                                        aria-selected="{{ $i === 0 ? 'true' : 'false' }}" tabindex="{{ $i === 0 ? '0' : '-1' }}" style="--i: {{ $i }}">
                                    <span class="sol-type-name">{{ loc($type) }}</span><span class="sol-type-bar" aria-hidden="true"><i></i></span>
                                </button>
                            @endforeach
                        </div>
                        <div class="sol-setup" id="sol-setup" role="tabpanel" aria-labelledby="sol-tab-{{ $firstType->key }}" data-on="{{ __('On') }}" data-off="{{ __('Off') }}">
                            <p class="sol-setup-head">{{ __('KBI turns on') }} · <b>{{ loc($firstType) }}</b></p>
                            <ul class="sol-core" aria-label="{{ __('Always on') }}">
                                @foreach ([__('Point of sale'), __('Inventory'), __('Expenses & debts'), __('Reports')] as $core)
                                    <li>{{ icon_svg('check', 'h-4 w-4') }}{{ $core }}</li>
                                @endforeach
                            </ul>
                            <ul class="sol-mods">
                                @foreach ($capabilities as $cap => $label)
                                    @php($on = in_array($cap, $firstType->capabilities ?? [], true))
                                    <li @class(['sol-mod', 'is-on' => $on]) data-cap="{{ $cap }}" style="--n: {{ $loop->index }}">
                                        <span class="sol-switch" aria-hidden="true"><i></i></span><span class="sol-mod-name">{{ __($label) }}</span>
                                        <span class="sr-only" data-state>{{ $on ? __('On') : __('Off') }}</span>
                                    </li>
                                @endforeach
                            </ul>
                            <a href="{{ route('register', ['type' => $firstType->key]) }}" class="btn btn-primary sol-start" data-href="{{ route('register') }}">{{ __('Start free with this setup') }} <span aria-hidden="true">→</span></a>
                        </div>
                    </div>
                </div>
            </div>
        @endif
        <div class="mt-12 grid sm:grid-cols-2 lg:grid-cols-4 gap-5">
            {{-- Cafés & restaurants: orders keep arriving from table QR codes --}}
            <article class="sol-card" x-data x-reveal style="--i: 0">
                <div class="sol-vis sol-cafe" aria-hidden="true">
                    <div class="sol-tent"><span class="sol-tent-qr">{{ icon_svg('qr-code', 'h-7 w-7') }}</span><span>Table 4</span></div>
                    <div class="sol-ticker"><div class="sol-ticker-track">
                        @foreach ([['#1046', 'Table 4', '$3.00'], ['#1047', 'Takeaway', '$2.50'], ['#1048', 'Table 3', '$5.75'], ['#1049', 'Table 7', '$3.25'], ['#1046', 'Table 4', '$3.00']] as [$n, $w, $v])
                            <p class="sol-row"><b>{{ $n }}</b><em>{{ $v }}</em><span>{{ $w }}</span></p>
                        @endforeach
                    </div></div>
                    <img class="sol-cup" src="{{ asset('images/story/iced-milk-coffee.webp') }}" alt="" width="64" height="64" loading="lazy">
                </div>
                <div class="sol-copy"><h3>{{ __('Cafés & restaurants') }}</h3><p>{{ __('Table QR ordering, modifiers like size and sugar, kitchen display.') }}</p></div>
            </article>

            {{-- Shops & mini-marts: scan, the receipt builds itself --}}
            <article class="sol-card" x-data x-reveal style="--i: 1">
                <div class="sol-vis sol-mart" aria-hidden="true">
                    <div class="sol-barcode"><span class="sol-beam"></span></div>
                    <div class="sol-receipt">
                        <p style="--r: 0"><span>Rice 5kg</span><b>$6.50</b></p>
                        <p style="--r: 1"><span>Oil 1L</span><b>$3.20</b></p>
                        <p style="--r: 2"><span>Fish sauce</span><b>$1.40</b></p>
                        <p class="sol-total" style="--r: 3"><span>Total</span><b>$11.10</b></p>
                    </div>
                </div>
                <div class="sol-copy"><h3>{{ __('Shops & mini-marts') }}</h3><p>{{ __('Barcode POS, stock by branch, supplier purchases and low-stock alerts.') }}</p></div>
            </article>

            {{-- Clothing & electronics: one product, many variants, stock per variant --}}
            <article class="sol-card" x-data x-reveal style="--i: 2">
                <div class="sol-vis sol-fashion" aria-hidden="true">
                    <svg class="sol-shirt" viewBox="0 0 120 110"><path d="M38 8 L22 14 L4 34 L20 48 L28 40 V104 H92 V40 L100 48 L116 34 L98 14 L82 8 C78 18 70 22 60 22 C50 22 42 18 38 8Z"/></svg>
                    <div class="sol-variants">
                        <p class="sol-swatches"><i style="--c: #2f7d4f"></i><i style="--c: #171a18"></i><i style="--c: #d9b98c"></i></p>
                        <p class="sol-sizes"><span>S</span><span>M</span><span>L</span><span>XL</span></p>
                        <p class="sol-stock"><span>12</span><span>7</span><span>3</span></p>
                    </div>
                </div>
                <div class="sol-copy"><h3>{{ __('Clothing & electronics') }}</h3><p>{{ __('Variants by size and colour, SKU tracking and stock per variant.') }}</p></div>
            </article>

            {{-- Salons & services: the day fills with bookings --}}
            <article class="sol-card" x-data x-reveal style="--i: 3">
                <div class="sol-vis sol-salon" aria-hidden="true">
                    <div class="sol-day">
                        @foreach (['9:00', '10:00', '11:00', '12:00'] as $h)<p class="sol-hour"><span>{{ $h }}</span></p>@endforeach
                        <div class="sol-appt" style="--a: 0; top: 10px; height: 38px"><b>Haircut</b><span>Dara · 45 min</span></div>
                        <div class="sol-appt is-alt" style="--a: 1; top: 58px; height: 52px"><b>Nails</b><span>Sophea · 60 min</span></div>
                        <div class="sol-appt" style="--a: 2; top: 120px; height: 34px"><b>Hair wash</b><span>Vanna · 30 min</span></div>
                        <span class="sol-now"></span>
                    </div>
                </div>
                <div class="sol-copy"><h3>{{ __('Salons & services') }}</h3><p>{{ __('Services with duration, appointments and staff assignment.') }}</p></div>
            </article>
        </div>
    </section>

    {{-- How it works --}}
    <section class="mx-auto max-w-6xl px-5 py-12" aria-labelledby="how-title">
        <h2 id="how-title" class="text-[32px] sm:text-[40px] font-bold tracking-tight text-center" x-data x-reveal>{{ __('Up and running in an afternoon.') }}</h2>
        <ol class="mt-12 grid md:grid-cols-3 gap-8">
            @foreach ([[__('Create your business'), __('Sign up free, choose your business type and set your riel rate.')], [__('Add products & tables'), __('Type them in or import from Excel. Print a QR code for each table.')], [__('Start selling'), __('Take orders from the POS, QR menu or online store. KBI keeps the books.')]] as $i => [$title, $text])
                <li x-data x-reveal style="transition-delay: {{ $i * 80 }}ms"><span class="grid place-items-center h-10 w-10 rounded-full bg-ink text-white font-semibold tabular-nums">{{ $i + 1 }}</span>
                    <h3 class="mt-4 text-lg font-semibold">{{ $t('step_'.($i + 1), 'title', $title) }}</h3><p class="mt-1.5 text-muted">{{ $t('step_'.($i + 1), 'body', $text) }}</p></li>
            @endforeach
        </ol>
    </section>

    {{-- Pricing: a growth path instead of plan cards; the heading rises in word by word. --}}
    @php($priceTitle = __('Start free. Grow when you are ready.'))
    <section id="pricing" class="mx-auto max-w-6xl px-5 py-20 scroll-mt-16" aria-labelledby="price-title">
        <div class="text-center" x-data x-reveal>
            <p class="eyebrow">{{ __('Pricing') }}</p>
            <h2 id="price-title" class="path-title mt-3 text-[32px] sm:text-[44px] font-bold leading-[1.08] tracking-tight" aria-label="{{ $priceTitle }}">@foreach (preg_split('/\s+/u', trim($priceTitle)) as $w => $word)<span class="path-word" style="--w: {{ $w }}" aria-hidden="true">{{ $word }}</span>{{ $loop->last ? '' : ' ' }}@endforeach</h2>
        </div>
        @include('site.partials.plan-path', ['plans' => $plans])
    </section>

    {{-- FAQ --}}
    @if ($faq->isNotEmpty())
        <section class="mx-auto max-w-3xl px-5 py-12" aria-labelledby="faq-title">
            <h2 id="faq-title" class="text-[28px] sm:text-[36px] font-bold tracking-tight text-center">{{ __('Questions') }}</h2>
            <div class="mt-8 divide-hair">
                @foreach ($faq as $f)
                    <details class="group py-4">
                        <summary class="flex items-center justify-between gap-4 cursor-pointer list-none text-[17px] font-semibold">{{ $f->title() }}<span class="transition-transform group-open:rotate-180 shrink-0">{{ icon_svg('chevron-down', 'h-5 w-5 text-muted') }}</span></summary>
                        <p class="mt-2 text-muted whitespace-pre-line">{{ $f->body() }}</p>
                    </details>
                @endforeach
            </div>
        </section>
    @endif

    {{--
        CTA: KBI's goal, shown — the tools a shop juggles today (paper ledger, cash box, receipts, spreadsheets,
        phone orders, stock counts) drift for a moment, then glide into one place: KBI. CSS only, plays once
        when the block scrolls in; without JavaScript or with reduced motion it shows the finished state.
    --}}
    <section class="mx-auto max-w-6xl px-5 pt-12">
        <div class="cta-block" x-data x-reveal>
            <div class="cta-stage" aria-hidden="true">
                <span class="cta-ring"></span><span class="cta-ring" style="--ring: 1"></span>
                @foreach ([['book-open', __('Paper ledger'), -30, -33, -6], ['banknote', __('Cash box'), 28, -36, 5], ['receipt', __('Paper receipts'), -36, 2, 4], ['file-text', __('Spreadsheets'), 34, 4, -4], ['phone', __('Phone orders'), -24, 36, 3], ['package', __('Stock counts'), 26, 38, -5]] as $i => [$icon, $label, $x, $y, $r])
                    <span class="cta-chip" style="--i: {{ $i }}; --x: {{ $x }}; --y: {{ $y }}; --r: {{ $r }}deg"><span>{{ icon_svg($icon, 'h-4 w-4') }}{{ $label }}</span></span>
                @endforeach
                <span class="cta-core"><img src="{{ asset('images/kbi-logo-192.png') }}" alt="" width="64" height="64" decoding="async"></span>
            </div>
            <div class="cta-copy">
                <h2 class="text-[32px] sm:text-[44px] font-bold leading-[1.08] tracking-tight">{{ $t('cta', 'title', __('Your business, finally in one place.')) }}</h2>
                <p class="mt-4 text-lg text-white/70 max-w-md">{{ $t('cta', 'body', __('Built for shops, cafés and service businesses across Cambodia.')) }}</p>
                <div class="mt-8 flex flex-col sm:flex-row gap-3">
                    <a href="{{ route('register') }}" class="btn btn-lg bg-white text-ink hover:bg-white/90">{{ __('Start free') }}</a>
                    <a href="{{ route('contact') }}" class="btn btn-lg text-white ring-1 ring-inset ring-white/30 hover:bg-white/10">{{ __('Talk to us') }}</a>
                </div>
            </div>
        </div>
    </section>
</x-layouts.site>
