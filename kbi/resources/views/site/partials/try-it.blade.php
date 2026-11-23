{{--
    "Try it": three hands-on demos on clearly labelled sample data (resources/js/demo/try-it.js, css/try-it.css).
    · Ledger — add a sale or an expense; totals glide to their new values.
    · Digital menu — a guest at table 4 picks items and sends the order to the kitchen.
    · Dashboard — a preview card; clicking the Dashboard tab or "Open dashboard" pops the full sample dashboard
      out of the card: totals count up, the revenue line draws itself, profit and top sellers settle in.
    Figures come from resources/js/demo/dashboard.js (the same sample shop JJ answers about); the preview
    numbers below are that file's last-30-days totals.
--}}
@php
    $km = app()->getLocale() === 'km';
    $menuItems = [
        ['id' => 'iced-milk-coffee', 'cat' => 'coffee', 'en' => 'Iced milk coffee', 'km' => 'កាហ្វេទឹកដោះគោទឹកកក', 'cents' => 150],
        ['id' => 'latte', 'cat' => 'coffee', 'en' => 'Latte', 'km' => 'ឡាតេ', 'cents' => 225],
        ['id' => 'green-milk-tea', 'cat' => 'tea', 'en' => 'Green milk tea', 'km' => 'តែបៃតងទឹកដោះគោ', 'cents' => 175],
        ['id' => 'num-pang', 'cat' => 'food', 'en' => 'Num pang', 'km' => 'នំបុ័ងសាច់', 'cents' => 250],
    ];
    $itemNames = collect($menuItems)->mapWithKeys(fn (array $item) => [$item['id'] => $km ? $item['km'] : $item['en']]);
    $arrow = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M17 7 7 17"/><path d="M17 17H7V7"/></svg>';
@endphp
<section id="demo" class="try bg-mist py-20 scroll-mt-16" aria-labelledby="demo-title" x-data="kbiTryIt">
    <div class="mx-auto max-w-6xl px-5">
        <div class="text-center max-w-2xl mx-auto" x-data x-reveal>
            <p class="eyebrow">{{ __('Try it') }}</p>
            <h2 id="demo-title" class="mt-3 text-[32px] sm:text-[44px] font-bold leading-[1.08] tracking-tight">{{ __('See KBI work — right here.') }}</h2>
            <p class="mt-3 text-muted">{{ __('Every demo below uses clearly labelled sample data.') }}</p>
        </div>

        <div class="try-tabs-wrap">
            <div class="try-tabs" role="tablist" aria-label="{{ __('Demos') }}">
                <span class="try-tabs-pill" aria-hidden="true"></span>
                @foreach (['ledger' => ['wallet', __('Ledger')], 'menu' => ['qr-code', __('Digital menu')], 'dash' => ['chart-column', __('Dashboard')]] as $key => [$icon, $label])
                    <button type="button" role="tab" id="demo-tab-{{ $key }}" data-tab="{{ $key }}" aria-controls="demo-panel-{{ $key }}" aria-selected="{{ $key === 'ledger' ? 'true' : 'false' }}" tabindex="{{ $key === 'ledger' ? '0' : '-1' }}">{{ icon_svg($icon, 'h-[17px] w-[17px]') }}<span>{{ $label }}</span></button>
                @endforeach
            </div>
        </div>

        <div class="try-stage">
            {{-- Ledger --}}
            <div class="try-panel" id="demo-panel-ledger" role="tabpanel" aria-labelledby="demo-tab-ledger" x-data="kbiLedger"
                 data-error-desc="{{ __('Enter a description (up to 40 characters).') }}" data-error-amount="{{ __('Enter an amount above $0.') }}"
                 data-just-now="{{ __('Just now') }}" data-rows="{{ json_encode([[__('Coffee sales'), 'sale', 12550, '7:30'], [__('Milk & sugar'), 'expense', 1800, '9:15'], [__('Num pang'), 'sale', 6200, '11:40'], [__('Electricity'), 'expense', 600, '12:10']], JSON_UNESCAPED_UNICODE) }}">
                <div class="try-card ledger">
                    <header class="try-head"><p class="try-title">{{ __('Today’s ledger') }}</p><span class="try-chip">{{ __('Sample data') }}</span></header>
                    <div class="ledger-stats">
                        <div><p class="try-label">{{ __('Money in') }}</p><p class="ledger-num is-in" x-text="shown.in">$187.50</p></div>
                        <div><p class="try-label">{{ __('Money out') }}</p><p class="ledger-num" x-text="shown.out">$24.00</p></div>
                        <div><p class="try-label">{{ __('Difference') }}</p><p class="ledger-num" :class="totals.diffCents < 0 && 'is-neg'" x-text="shown.diff">$163.50</p></div>
                    </div>
                    <form class="ledger-form" @submit.prevent="add()" novalidate>
                        <div class="try-seg" role="group" aria-label="{{ __('Type') }}">
                            <button type="button" :aria-pressed="(kind === 'sale').toString()" aria-pressed="true" @click="kind = 'sale'">{{ __('Sale') }}</button>
                            <button type="button" :aria-pressed="(kind === 'expense').toString()" aria-pressed="false" @click="kind = 'expense'">{{ __('Expense') }}</button>
                        </div>
                        <label class="sr-only" for="ledger-desc">{{ __('Description') }}</label>
                        <input id="ledger-desc" class="ledger-input" x-model="desc" @input="edited('desc')" maxlength="40" autocomplete="off" placeholder="{{ __('Description') }}" :aria-invalid="(error === 'desc').toString()" aria-describedby="ledger-error">
                        <div class="ledger-amount">
                            <span aria-hidden="true">$</span>
                            <label class="sr-only" for="ledger-amount">{{ __('Amount') }}</label>
                            <input id="ledger-amount" class="ledger-input" x-model="amount" @input="edited('amount')" inputmode="decimal" autocomplete="off" placeholder="0.00" :aria-invalid="(error === 'amount').toString()" aria-describedby="ledger-error">
                        </div>
                        <button class="btn btn-primary ledger-add">{{ icon_svg('plus', 'h-4 w-4') }}{{ __('Add') }}</button>
                    </form>
                    <p id="ledger-error" class="ledger-error" aria-live="polite" x-text="errorText"></p>
                    <ul class="ledger-rows" aria-label="{{ __('Today’s ledger') }}">
                        <template x-for="row in rows" :key="row.id">
                            <li class="ledger-row" :class="row.fresh && 'is-fresh'">
                                <span class="ledger-icon" :class="row.kind === 'sale' ? 'is-in' : 'is-out'">{!! $arrow !!}</span>
                                <span class="ledger-desc"><span x-text="row.desc"></span><small x-text="row.time"></small></span>
                                <span class="ledger-amt" :class="row.kind === 'sale' && 'is-in'" x-text="money(row.kind === 'sale' ? row.cents : -row.cents)"></span>
                                <button type="button" class="ledger-del" @click="remove(row.id)" :aria-label="@js(__('Remove')) + ': ' + row.desc">{{ icon_svg('x', 'h-3.5 w-3.5') }}</button>
                            </li>
                        </template>
                    </ul>
                </div>
                <p class="try-note">{{ __('In KBI, sales are recorded automatically from orders — this sample lets you try the idea.') }}</p>
            </div>

            {{-- Digital menu --}}
            <div class="try-panel" id="demo-panel-menu" role="tabpanel" aria-labelledby="demo-tab-menu" hidden x-data="kbiMenu"
                 data-sent="{{ __('Order #:n · Table :t', ['t' => 4]) }}"
                 data-items="{{ json_encode(collect($menuItems)->map(fn ($i) => ['id' => $i['id'], 'cents' => $i['cents'], 'name' => $itemNames[$i['id']]])->all(), JSON_UNESCAPED_UNICODE) }}">
                <div class="menu-demo">
                    <div class="phone" aria-label="{{ __('Digital menu') }} · {{ __('Sample data') }}" role="group">
                        <div class="phone-screen">
                            <header class="phone-head">
                                <p class="phone-shop">Sokha Coffee</p>
                                <p class="phone-sub">{{ __('Table :t', ['t' => 4]) }} · {{ __('Sample data') }}</p>
                                <div class="phone-cats" role="group" aria-label="{{ __('Menu categories') }}">
                                    @foreach (['all' => __('All'), 'coffee' => __('Coffee'), 'tea' => __('Tea'), 'food' => __('Food')] as $cat => $label)
                                        <button type="button" :aria-pressed="(cat === '{{ $cat }}').toString()" aria-pressed="{{ $cat === 'all' ? 'true' : 'false' }}" @click="cat = '{{ $cat }}'">{{ $label }}</button>
                                    @endforeach
                                </div>
                            </header>
                            <ul class="phone-items">
                                @foreach ($menuItems as $item)
                                    <li class="phone-item" x-show="cat === 'all' || cat === '{{ $item['cat'] }}'" x-transition.opacity.duration.250ms>
                                        <img src="{{ asset('images/demo/'.$item['id'].'.webp') }}" alt="" width="64" height="64" loading="lazy" decoding="async">
                                        <div class="phone-item-text">
                                            <p>{{ $km ? $item['km'] : $item['en'] }}</p>
                                            <p class="phone-item-alt" lang="{{ $km ? 'en' : 'km' }}">{{ $km ? $item['en'] : $item['km'] }}</p>
                                            <p class="phone-price">{{ money($item['cents'], 'USD') }}</p>
                                        </div>
                                        <div class="phone-qty">
                                            <button type="button" class="phone-step" x-show="qty('{{ $item['id'] }}') > 0" x-cloak @click="remove('{{ $item['id'] }}')" aria-label="{{ __('Remove one :item', ['item' => $itemNames[$item['id']]]) }}">{{ icon_svg('minus', 'h-3.5 w-3.5') }}</button>
                                            <span class="phone-count" x-show="qty('{{ $item['id'] }}') > 0" x-cloak x-text="qty('{{ $item['id'] }}')"></span>
                                            <button type="button" class="phone-step is-add" @click="add('{{ $item['id'] }}')" aria-label="{{ __('Add :item', ['item' => $itemNames[$item['id']]]) }}">{{ icon_svg('plus', 'h-3.5 w-3.5') }}</button>
                                        </div>
                                    </li>
                                @endforeach
                            </ul>
                            <div class="phone-bar" :class="summary.count && 'is-on'">
                                <button type="button" class="phone-cart" @click="sheet = true" :disabled="!summary.count" disabled>
                                    <span><b x-text="summary.count">0</b> · {{ __('View order') }}</span><span x-text="money(summary.totalCents)">$0.00</span>
                                </button>
                            </div>
                            <div class="phone-sheet" x-show="sheet" x-cloak x-transition:enter="sheet-move" x-transition:enter-start="sheet-hidden" x-transition:enter-end="sheet-shown" x-transition:leave="sheet-move" x-transition:leave-start="sheet-shown" x-transition:leave-end="sheet-hidden" @keydown.escape.stop="sheet = false">
                                <p class="phone-sheet-title">{{ __('Your order') }} · {{ __('Table :t', ['t' => 4]) }}</p>
                                <ul class="phone-lines">
                                    <template x-for="line in lines" :key="line.id">
                                        <li><span><b x-text="line.qty + '×'"></b> <span x-text="line.name"></span></span><span x-text="money(line.cents)"></span></li>
                                    </template>
                                </ul>
                                <p class="phone-total"><span>{{ __('Total') }}</span><span x-text="money(summary.totalCents)"></span></p>
                                <button type="button" class="btn btn-primary w-full" @click="send()">{{ __('Send to kitchen') }}</button>
                                <button type="button" class="phone-link" @click="sheet = false">{{ __('Keep ordering') }}</button>
                            </div>
                            <div class="phone-sent" x-show="sent" x-cloak x-transition.opacity.duration.300ms role="status">
                                <span class="phone-sent-check">{{ icon_svg('circle-check', 'h-12 w-12') }}</span>
                                <p class="phone-sent-title">{{ __('Sent to the kitchen') }}</p>
                                <p class="phone-sent-sub" x-text="sentLabel"></p>
                                <button type="button" class="btn btn-secondary" @click="reset()">{{ __('New order') }}</button>
                            </div>
                        </div>
                    </div>
                    <div class="menu-side">
                        <h3>{{ __('Guests order from the table.') }}</h3>
                        <p>{{ __('They scan the table QR, choose and send — the order lands on your POS and kitchen screen at once.') }}</p>
                        <ol class="menu-steps">
                            <li><span>1</span>{{ __('Scan the QR on table 4') }}</li>
                            <li><span>2</span>{{ __('Tap + on what you like') }}</li>
                            <li><span>3</span>{{ __('Send it to the kitchen') }}</li>
                        </ol>
                    </div>
                </div>
            </div>

            {{-- Dashboard: preview card that opens the full sample dashboard --}}
            <div class="try-panel" id="demo-panel-dash" role="tabpanel" aria-labelledby="demo-tab-dash" hidden x-data="kbiDashboard"
                 data-locale="{{ $km ? 'km-KH' : 'en-US' }}" data-today="{{ __('Today') }}" data-names="{{ json_encode($itemNames, JSON_UNESCAPED_UNICODE) }}"
                 data-labels="{{ json_encode(['revenue' => __('Revenue'), 'cogs' => __('Cost of goods sold'), 'gross' => __('Gross profit (est.)'), 'expenses' => __('Expenses'), 'net' => __('Net profit (est.)'), 'sold' => __(':n sold'), 'orders' => __(':n orders'), 'summary' => __('Revenue per day over the last :days days: :total in total, best day :best (:date), today :today.')], JSON_UNESCAPED_UNICODE) }}">
                <div class="try-card dash-preview" data-origin>
                    <header class="try-head"><div><p class="try-title">{{ __('Last 30 days') }}</p><p class="try-sub">Sokha Coffee</p></div><span class="try-chip">{{ __('Sample data') }}</span></header>
                    <div class="dash-preview-nums">
                        <div><p class="try-label">{{ __('Revenue') }}</p><p class="dash-preview-big">$5,240.25</p></div>
                        <div><p class="try-label">{{ __('Net profit (est.)') }}</p><p class="dash-preview-big is-in">$2,265.65</p></div>
                    </div>
                    <svg class="dash-spark" viewBox="0 0 600 110" preserveAspectRatio="none" aria-hidden="true">
                        <defs><linearGradient id="dash-spark-fill" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2f7d4f" stop-opacity="0.16"/><stop offset="1" stop-color="#2f7d4f" stop-opacity="0"/></linearGradient></defs>
                        <path class="dash-spark-area" data-spark-area fill="url(#dash-spark-fill)"/><path class="dash-spark-line" data-spark-line/>
                    </svg>
                    <button type="button" class="btn btn-primary btn-lg dash-open" aria-haspopup="dialog" aria-controls="dash-dialog">{{ icon_svg('layout-dashboard', 'h-[18px] w-[18px]') }}{{ __('Open dashboard') }}</button>
                </div>

                <dialog class="dash-dialog" id="dash-dialog" aria-labelledby="dash-title">
                    <div class="dash-backdrop" data-close></div>
                    <div class="dash-panel" tabindex="-1">
                        <header class="dash-head">
                            <div class="dash-head-text"><p class="try-sub">Sokha Coffee · {{ __('Sample data') }}</p><h3 id="dash-title">{{ __('Dashboard') }}</h3></div>
                            <div class="try-seg dash-range" role="group" aria-label="{{ __('Period') }}">
                                <button type="button" data-range="30d" aria-pressed="true">{{ __('30 days') }}</button>
                                <button type="button" data-range="7d" aria-pressed="false">{{ __('7 days') }}</button>
                            </div>
                            <button type="button" class="dash-close" data-close aria-label="{{ __('Close') }}">{{ icon_svg('x', 'h-5 w-5') }}</button>
                        </header>
                        <div class="dash-body">
                            <div class="dash-kpis">
                                @foreach (['revenue' => [__('Revenue'), '$5,240.25'], 'orders' => [__('Orders'), '1,297'], 'average' => [__('Average order'), '$4.04'], 'net' => [__('Net profit (est.)'), '$2,265.65']] as $key => [$label, $value])
                                    <div class="dash-kpi" style="--k: {{ $loop->index }}"><p class="try-label">{{ $label }}</p><p class="dash-kpi-num @if ($key === 'net') is-in @endif" data-kpi="{{ $key }}">{{ $value }}</p></div>
                                @endforeach
                            </div>
                            <figure class="dash-chart">
                                <figcaption class="dash-chart-cap"><span>{{ __('Revenue per day') }}</span><span class="sr-only" data-summary></span></figcaption>
                                <div class="dash-chart-box" data-chart tabindex="0" aria-label="{{ __('Revenue per day') }}">
                                    <svg class="dash-svg" aria-hidden="true">
                                        <defs><linearGradient id="dash-fill" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2f7d4f" stop-opacity="0.2"/><stop offset="1" stop-color="#2f7d4f" stop-opacity="0"/></linearGradient></defs>
                                        <g class="dash-grid" data-grid></g>
                                        <path class="dash-area" data-area fill="url(#dash-fill)"/>
                                        <path class="dash-line" data-line/>
                                        <line class="dash-guide" data-guide/>
                                        <circle class="dash-pulse" data-pulse r="6"/>
                                        <circle class="dash-dot" data-dot r="5"/>
                                    </svg>
                                    <div class="dash-tip" data-tip hidden><b data-tip-amount></b><span data-tip-date></span></div>
                                </div>
                            </figure>
                            <div class="dash-cols">
                                <section class="dash-card" aria-labelledby="dash-profit-title">
                                    <h4 id="dash-profit-title">{{ __('Profit') }}</h4>
                                    <ul class="dash-pl" data-pl></ul>
                                    <p class="dash-hint">{{ __('Profit is always labelled as an estimate based on recorded costs and expenses.') }}</p>
                                </section>
                                <section class="dash-card" aria-labelledby="dash-top-title">
                                    <h4 id="dash-top-title">{{ __('Top sellers') }}</h4>
                                    <ul class="dash-top" data-top data-images="{{ asset('images/demo') }}"></ul>
                                </section>
                            </div>
                        </div>
                    </div>
                </dialog>
            </div>
        </div>
    </div>
</section>
