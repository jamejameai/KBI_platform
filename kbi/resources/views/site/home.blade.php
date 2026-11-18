@php
    $t = fn (string $key, string $field, string $fallback) => ($cms[$key] ?? null)?->{$field}() ?: $fallback;
@endphp
<x-layouts.site :title="__('Run your whole business in one place')" :description="__('KBI connects sales, inventory, digital menu ordering, finance and an AI assistant for Cambodian businesses — in Khmer and English.')">

    @if ($announcement)
        <div class="bg-mist text-center text-[14px] py-2.5 px-4"><span class="font-medium">{{ loc($announcement, 'title') }}</span> <span class="text-muted">{{ \Illuminate\Support\Str::limit(loc($announcement, 'body'), 120) }}</span></div>
    @endif

    {{-- Hero --}}
    <section class="relative overflow-hidden">
        <div class="mx-auto max-w-6xl px-5 pt-16 sm:pt-24 pb-12 text-center">
            <p class="eyebrow animate-[fade-up_var(--duration-slow)_var(--ease-out)_both]">Khmer Business Intelligence</p>
            <h1 class="mt-4 text-[40px] sm:text-[64px] font-bold leading-[1.05] tracking-[-0.035em] text-balance max-w-4xl mx-auto animate-[fade-up_var(--duration-slow)_var(--ease-out)_80ms_both]">
                {{ $t('hero', 'title', __('Run your whole business in one place.')) }}
            </h1>
            <p class="mt-5 text-lg sm:text-xl text-muted max-w-2xl mx-auto animate-[fade-up_var(--duration-slow)_var(--ease-out)_160ms_both]">
                {{ $t('hero', 'body', __('Sales, stock, QR ordering, customer debts and profit — connected, in Khmer and English, with an assistant that answers from your real numbers.')) }}
            </p>
            <div class="mt-8 flex flex-col sm:flex-row gap-3 justify-center animate-[fade-up_var(--duration-slow)_var(--ease-out)_240ms_both]">
                <a href="{{ route('register') }}" class="btn btn-primary btn-lg">{{ __('Start free') }}</a>
                <a href="#demo" class="btn btn-secondary btn-lg">{{ __('See it work') }}</a>
            </div>
            <p class="mt-4 text-[13px] text-muted">{{ __('Free plan available · No card needed · Works on any phone or computer') }}</p>
        </div>

        {{-- Product preview (sample data) --}}
        <div class="mx-auto max-w-5xl px-5 pb-20" x-data x-reveal>
            <div class="rounded-[28px] bg-mist p-3 sm:p-5">
                <div class="rounded-[20px] bg-white overflow-hidden ring-1 ring-black/5">
                    <div class="flex items-center justify-between px-5 py-3 border-b border-line">
                        <div class="flex items-center gap-2"><x-logo :size="24" /><span class="text-sm font-semibold">Sokha Coffee</span></div>
                        <span class="badge">{{ __('Sample data') }}</span>
                    </div>
                    <div class="p-5 grid grid-cols-2 lg:grid-cols-4 gap-3 bg-mist/60">
                        @foreach ([[__('Sales today'), '$187.50', '46 '.__('orders')], [__('Expenses'), '$24.00', __('Ingredients')], [__('Gross profit (est.)'), '$116.30', __('62% margin')], [__('Customers owe'), '$86.50', '4 '.__('customers')]] as [$l, $v, $h])
                            <div class="card p-4 text-left"><p class="text-[12.5px] text-muted">{{ $l }}</p><p class="mt-1 text-xl font-bold tabular-nums">{{ $v }}</p><p class="text-[12px] text-muted">{{ $h }}</p></div>
                        @endforeach
                    </div>
                    <div class="px-5 pb-5 bg-mist/60 grid lg:grid-cols-3 gap-3">
                        <div class="card p-4 lg:col-span-2 text-left">
                            <p class="text-sm font-semibold">{{ __('Last 14 days') }}</p>
                            <div class="mt-4 flex items-end gap-1.5 h-28" aria-hidden="true">
                                @foreach ([42, 55, 48, 61, 58, 70, 66, 52, 63, 74, 69, 80, 77, 88] as $i => $h)
                                    <span class="flex-1 rounded-t bg-ink animate-[fade-up_var(--duration-slow)_var(--ease-out)_both]" style="height: {{ $h }}%; animation-delay: {{ 300 + $i * 30 }}ms"></span>
                                @endforeach
                            </div>
                        </div>
                        <div class="card p-4 text-left">
                            <p class="text-sm font-semibold">{{ __('Kitchen') }}</p>
                            @foreach ([['#1046', __('Table 4'), '2× Iced milk coffee'], ['#1047', __('Takeaway'), '1× Num pang'], ['#1048', __('Table 2'), '3× Green milk tea']] as $i => [$n, $w, $it])
                                <div class="mt-3 flex items-center gap-3 {{ $i ? 'pt-3 border-t border-line' : '' }}">
                                    <span class="font-bold tabular-nums text-sm">{{ $n }}</span><span class="text-[13px] flex-1"><span class="block font-medium">{{ $w }}</span><span class="text-muted">{{ $it }}</span></span>
                                    @if (! $i)<span class="badge badge-dark !h-5 text-[11px]">{{ __('New') }}</span>@endif
                                </div>
                            @endforeach
                        </div>
                    </div>
                </div>
            </div>
        </div>
    </section>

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
                ['sparkles', 'feature_ai', __('AI intelligence'), __('Ask in Khmer or English. Answers come from your real records — never made up.')],
            ] as $i => [$icon, $key, $title, $text])
                <div x-data x-reveal style="transition-delay: {{ $i * 60 }}ms">
                    <span class="text-ink">{{ icon_svg($icon, 'h-6 w-6') }}</span>
                    <h3 class="mt-4 font-semibold">{{ $t($key, 'title', $title) }}</h3>
                    <p class="mt-1.5 text-[15px] text-muted">{{ $t($key, 'body', $text) }}</p>
                </div>
            @endforeach
        </div>
    </section>

    {{-- Interactive demos --}}
    <section id="demo" class="bg-mist py-20 scroll-mt-16" aria-labelledby="demo-title" x-data="{ tab: 'ai' }">
        <div class="mx-auto max-w-6xl px-5">
            <div class="text-center max-w-2xl mx-auto" x-data x-reveal>
                <p class="eyebrow">{{ __('Try it') }}</p>
                <h2 id="demo-title" class="mt-3 text-[32px] sm:text-[44px] font-bold tracking-tight">{{ __('See KBI work — right here.') }}</h2>
                <p class="mt-3 text-muted">{{ __('Every demo below uses clearly labelled sample data.') }}</p>
            </div>
            <div class="mt-8 flex justify-center">
                <div class="segmented bg-white" role="tablist" aria-label="{{ __('Demos') }}">
                    @foreach (['ai' => __('AI assistant'), 'ledger' => __('Ledger'), 'menu' => __('Digital menu'), 'dash' => __('Dashboard')] as $k => $label)
                        <button type="button" role="tab" @click="tab = '{{ $k }}'" :aria-selected="tab === '{{ $k }}'">{{ $label }}</button>
                    @endforeach
                </div>
            </div>
            <div class="mt-8 max-w-3xl mx-auto">
                <div x-show="tab === 'ai'" x-transition.opacity.duration.200ms><livewire:site.ai-demo :compact="true" /></div>

                {{-- Interactive ledger (client-side sample) --}}
                <div x-show="tab === 'ledger'" x-cloak x-transition.opacity.duration.200ms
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

    {{-- Solutions --}}
    <section class="mx-auto max-w-6xl px-5 py-20" aria-labelledby="sol-title">
        <div class="flex flex-col sm:flex-row sm:items-end justify-between gap-4" x-data x-reveal>
            <div class="max-w-xl"><p class="eyebrow">{{ __('Solutions') }}</p><h2 id="sol-title" class="mt-3 text-[32px] sm:text-[40px] font-bold tracking-tight">{{ __('Built for how your business works.') }}</h2></div>
            <a href="{{ route('solutions') }}" class="font-semibold underline underline-offset-4">{{ __('All solutions') }} →</a>
        </div>
        <div class="mt-10 grid sm:grid-cols-2 lg:grid-cols-4 gap-4">
            @foreach ([[__('Cafés & restaurants'), __('Table QR ordering, modifiers like size and sugar, kitchen display.')], [__('Shops & mini-marts'), __('Barcode POS, stock by branch, supplier purchases and low-stock alerts.')],
                [__('Clothing & electronics'), __('Variants by size and colour, SKU tracking and stock per variant.')], [__('Salons & services'), __('Services with duration, appointments and staff assignment.')]] as $i => [$title, $text])
                <div class="rounded-[var(--radius-card)] bg-mist p-6" x-data x-reveal style="transition-delay: {{ $i * 60 }}ms"><h3 class="font-semibold">{{ $title }}</h3><p class="mt-2 text-[15px] text-muted">{{ $text }}</p></div>
            @endforeach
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

    {{-- Pricing --}}
    <section id="pricing" class="mx-auto max-w-6xl px-5 py-20 scroll-mt-16" aria-labelledby="price-title">
        <div class="text-center" x-data x-reveal><p class="eyebrow">{{ __('Pricing') }}</p><h2 id="price-title" class="mt-3 text-[32px] sm:text-[40px] font-bold tracking-tight">{{ __('Start free. Grow when you are ready.') }}</h2></div>
        @include('site.partials.plans', ['plans' => $plans])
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

    {{-- CTA --}}
    <section class="mx-auto max-w-6xl px-5 pt-12">
        <div class="rounded-[28px] bg-ink text-white px-6 py-14 sm:py-20 text-center" x-data x-reveal>
            <h2 class="text-[32px] sm:text-[44px] font-bold tracking-tight">{{ $t('cta', 'title', __('Your business, finally in one place.')) }}</h2>
            <p class="mt-3 text-white/70 max-w-xl mx-auto">{{ $t('cta', 'body', __('Built for shops, cafés and service businesses across Cambodia.')) }}</p>
            <div class="mt-8 flex flex-col sm:flex-row gap-3 justify-center">
                <a href="{{ route('register') }}" class="btn btn-lg bg-white text-ink hover:bg-white/90">{{ __('Start free') }}</a>
                <a href="{{ route('contact') }}" class="btn btn-lg text-white ring-1 ring-inset ring-white/30 hover:bg-white/10">{{ __('Talk to us') }}</a>
            </div>
        </div>
    </section>
</x-layouts.site>
