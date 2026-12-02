<div class="kbi-dash">
    @php
        $chartKey = implode('-', [$period, $granularity, $metric, $customFrom, $customTo, $s['orders'], $s['revenue'], $s['expenses']]);
    @endphp

    {{-- 1. Dashboard Header (below Top Navigation) --}}
    <div class="flex flex-col gap-4">
        <div class="flex flex-col sm:flex-row sm:items-end justify-between gap-4">
            <div>
                <div class="flex items-center gap-2.5 flex-wrap">
                    <h1 class="text-[26px] sm:text-[28px] font-bold tracking-[-0.025em] text-[#202522] leading-tight">
                        {{ __('Dashboard') }}
                    </h1>
                    <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-[12px] font-semibold bg-[#E5F1E9] text-[#168653]">
                        {{ $periodRangeLabel }}
                    </span>
                </div>
                <p class="mt-1 text-[14px] text-[#747E78]">
                    {{ __('Monitor your business performance and sales activities in real time.') }}
                </p>
            </div>

            <div class="flex items-center flex-wrap gap-2.5">
                <span class="inline-flex items-center gap-2 h-10 px-3.5 rounded-[11px] bg-white border border-[#E5E9E6] text-[13px] font-medium text-[#747E78]">
                    {{ icon_svg('calendar', 'h-4 w-4 text-[#168653]') }}
                    <span>{{ local_time(now(), 'l, j F Y') }}</span>
                </span>

                @if ($this->can('reports.view'))
                    <a href="{{ route('app.reports') }}" wire:navigate
                       class="inline-flex items-center gap-2 h-10 px-4 rounded-[11px] text-[13.5px] font-semibold bg-[#168653] text-white hover:bg-[#126B42] transition-colors">
                        {{ icon_svg('file-text', 'h-4 w-4') }}
                        <span>{{ __('Create Report') }}</span>
                    </a>
                @endif
            </div>
        </div>

        {{-- Date Range Filter Bar --}}
        <div class="flex flex-col md:flex-row md:items-center justify-between gap-3">
            <div class="dash-filter-bar" role="tablist" aria-label="{{ __('Date range') }}">
                @foreach ([
                    'today' => __('Today'),
                    'last_7_days' => __('Last 7 Days'),
                    'last_30_days' => __('Last 30 Days'),
                    'this_month' => __('This Month'),
                    'custom' => __('Custom Range'),
                ] as $key => $label)
                    <button type="button" role="tab"
                            wire:click="setPeriod('{{ $key }}')"
                            aria-selected="{{ $period === $key ? 'true' : 'false' }}"
                            class="dash-filter-btn">
                        {{ $label }}
                    </button>
                @endforeach
            </div>

            @if ($period === 'custom')
                <div class="flex flex-wrap items-center gap-2 bg-white border border-[#E5E9E6] rounded-[12px] px-3 py-1.5">
                    {{ icon_svg('calendar', 'h-4 w-4 text-[#747E78]') }}
                    <input type="date" wire:model.live="customFrom" aria-label="{{ __('Start date') }}"
                           class="text-[13px] text-[#202522] bg-transparent border-0 focus:outline-none tabular-nums" />
                    <span class="text-[#747E78] text-[12px]">—</span>
                    <input type="date" wire:model.live="customTo" aria-label="{{ __('End date') }}"
                           class="text-[13px] text-[#202522] bg-transparent border-0 focus:outline-none tabular-nums" />
                </div>
            @endif
        </div>
    </div>

    {{-- Reactive Dashboard Body --}}
    <div wire:loading.class="opacity-60" wire:target="setPeriod,setGranularity,setMetric,customFrom,customTo" class="transition-opacity duration-150">

        {{-- 2. Five Premium KPI Cards with Mini Sparklines --}}
        <section class="mt-6" aria-label="{{ __('Key performance statistics') }}">
            <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-5 gap-4">
                @foreach ($kpis as $kpiKey => $kpi)
                    @php
                        $d = $kpi['delta'];
                        $isPositive = $d['direction'] === 'up';
                        $deltaClass = $isPositive ? 'dash-delta--positive' : ($d['direction'] === 'down' ? 'dash-delta--negative' : 'dash-delta--neutral');
                        $sparkStroke = $isPositive || $d['direction'] === 'flat' ? '#168653' : '#747E78';
                        $sparkFill = $isPositive || $d['direction'] === 'flat' ? '#E5F1E9' : '#F3F5F4';
                    @endphp
                    <{{ $kpi['href'] ? 'a' : 'div' }}
                        @if ($kpi['href']) href="{{ $kpi['href'] }}" wire:navigate @endif
                        class="dash-card {{ $kpi['href'] ? 'dash-card--interactive block' : '' }} p-5 flex flex-col justify-between">
                        <div class="flex items-start justify-between gap-3">
                            <p class="text-[13px] font-medium text-[#747E78]">{{ $kpi['title'] }}</p>
                            <span class="dash-kpi-icon {{ $kpiKey === 'orders' ? 'dash-kpi-icon--gray' : '' }}">
                                {{ icon_svg($kpi['icon'], 'h-[18px] w-[18px]') }}
                            </span>
                        </div>

                        <div class="mt-3 flex items-end justify-between gap-2">
                            <p class="text-[25px] font-bold tracking-[-0.025em] tabular-nums leading-none text-[#202522]">
                                {{ $kpi['value'] }}
                            </p>

                            {{-- Mini Trend Sparkline --}}
                            <svg viewBox="0 0 84 28" class="w-[74px] h-[26px] shrink-0 overflow-visible" aria-hidden="true">
                                @if ($kpi['spark']['area'])
                                    <path d="{{ $kpi['spark']['area'] }}" fill="{{ $sparkFill }}" opacity="0.85" />
                                @endif
                                <path d="{{ $kpi['spark']['line'] }}" fill="none" stroke="{{ $sparkStroke }}"
                                      stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" />
                            </svg>
                        </div>

                        <div class="mt-3.5 pt-3 border-t border-[#EEF1EF] flex items-center justify-between gap-2">
                            <span class="dash-delta {{ $deltaClass }}">
                                @if ($d['direction'] === 'up')
                                    {{ icon_svg('trending-up', 'h-3 w-3') }}
                                @elseif ($d['direction'] === 'down')
                                    {{ icon_svg('trending-down', 'h-3 w-3') }}
                                @endif
                                <span>{{ $d['label'] }}</span>
                            </span>
                            <span class="text-[11.5px] text-[#747E78] truncate">{{ $comparisonLabel }}</span>
                        </div>
                    </{{ $kpi['href'] ? 'a' : 'div' }}>
                @endforeach
            </div>

            @if ($s['cost_data_incomplete'])
                <div class="mt-3.5 flex items-center gap-2.5 px-4 py-2.5 rounded-[12px] bg-[#F0F7F2] border border-[#E5E9E6] text-[13px] text-[#202522]">
                    {{ icon_svg('info', 'h-4 w-4 shrink-0 text-[#168653]') }}
                    <span>{{ __('Some products sold have no cost price, so profit is overstated. Add cost prices in Products.') }}</span>
                </div>
            @endif
        </section>

        {{-- 3. Main Analytics Row: Large Revenue Overview (Left) + Sales by Category Donut (Right) --}}
        <div class="grid grid-cols-1 lg:grid-cols-12 gap-5 mt-6">
            {{-- Large Revenue Overview Line/Area Chart --}}
            <section class="dash-card p-5 sm:p-6 lg:col-span-8 flex flex-col justify-between" aria-labelledby="revenue-overview-title">
                <div class="flex flex-col gap-3">
                    <div class="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
                        <div>
                            <h2 id="revenue-overview-title" class="text-[17px] font-semibold text-[#202522]">
                                {{ __('Revenue Overview') }}
                            </h2>
                            <p class="text-[13px] text-[#747E78] mt-0.5">
                                {{ __('Track revenue, operating expenses, and order volume over time') }}
                            </p>
                        </div>

                        {{-- Interval Toggle --}}
                        <div class="dash-subtab self-start sm:self-auto" role="tablist" aria-label="{{ __('Chart interval') }}">
                            @foreach (['daily' => __('Daily'), 'weekly' => __('Weekly'), 'monthly' => __('Monthly')] as $gKey => $gLabel)
                                <button type="button" role="tab"
                                        wire:click="setGranularity('{{ $gKey }}')"
                                        aria-selected="{{ $granularity === $gKey ? 'true' : 'false' }}">
                                    {{ $gLabel }}
                                </button>
                            @endforeach
                        </div>
                    </div>

                    {{-- Metric Filter Tabs + Legend --}}
                    <div class="flex flex-wrap items-center justify-between gap-3 pt-1">
                        <div class="dash-subtab" role="tablist" aria-label="{{ __('Chart metric') }}">
                            @foreach ([
                                'all' => __('All'),
                                'revenue' => __('Revenue'),
                                'expenses' => __('Expenses'),
                                'orders' => __('Orders'),
                            ] as $mKey => $mLabel)
                                <button type="button" role="tab"
                                        wire:click="setMetric('{{ $mKey }}')"
                                        aria-selected="{{ $metric === $mKey ? 'true' : 'false' }}">
                                    {{ $mLabel }}
                                </button>
                            @endforeach
                        </div>

                        <div class="flex items-center gap-4 text-[12.5px] text-[#747E78]">
                            @if ($metric === 'all' || $metric === 'revenue')
                                <span class="inline-flex items-center gap-1.5">
                                    <span class="h-2.5 w-2.5 rounded-full bg-[#168653]"></span>
                                    {{ __('Sales Revenue') }}
                                </span>
                            @endif
                            @if ($metric === 'all' || $metric === 'expenses')
                                <span class="inline-flex items-center gap-1.5">
                                    <span class="h-2.5 w-2.5 rounded-full bg-[#747E78]"></span>
                                    {{ __('Expenses') }}
                                </span>
                            @endif
                            @if ($metric === 'orders')
                                <span class="inline-flex items-center gap-1.5">
                                    <span class="h-2.5 w-2.5 rounded-full bg-[#168653]"></span>
                                    {{ __('Completed Orders') }}
                                </span>
                            @endif
                        </div>
                    </div>
                </div>

                <div class="mt-5" wire:key="rev-line-{{ $chartKey }}">
                    @if (! $lineChart['hasData'])
                        <div class="h-[268px] rounded-[14px] bg-[#F3F5F4] border border-dashed border-[#E5E9E6] flex flex-col items-center justify-center text-center px-4">
                            <span class="text-[#747E78]">
                                {{ icon_svg('activity', 'h-6 w-6') }}
                            </span>
                            <p class="mt-2.5 text-[14px] font-semibold text-[#202522]">{{ __('No activity in this period') }}</p>
                            <p class="mt-0.5 text-[12.5px] text-[#747E78]">{{ __('Complete a POS sale or record an expense to see live trends.') }}</p>
                        </div>
                    @else
                        <div class="relative w-full select-none"
                             x-data="{ hover: null, pts: @js($lineChart['points']) }"
                             @mouseleave="hover = null">
                            {{-- Interactive Floating Tooltip --}}
                            <div x-show="hover !== null" x-cloak class="dash-tooltip"
                                 :style="hover !== null ? `left: ${pts[hover].tooltipLeftPct}%` : ''">
                                <p class="text-[11px] font-medium text-[#A8B2AC] mb-1.5" x-text="hover !== null ? pts[hover].label : ''"></p>
                                <div class="space-y-1 tabular-nums">
                                    @if ($lineChart['showRevenue'])
                                        <div class="flex items-center justify-between gap-4">
                                            <span class="inline-flex items-center gap-1.5 text-[#E5F1E9]">
                                                <span class="h-2 w-2 rounded-full bg-[#168653]"></span>{{ __('Revenue') }}
                                            </span>
                                            <span class="font-semibold text-white" x-text="hover !== null ? pts[hover].revenueFmt : ''"></span>
                                        </div>
                                    @endif
                                    @if ($lineChart['showExpenses'])
                                        <div class="flex items-center justify-between gap-4">
                                            <span class="inline-flex items-center gap-1.5 text-[#D2DAD5]">
                                                <span class="h-2 w-2 rounded-full bg-[#747E78]"></span>{{ __('Expenses') }}
                                            </span>
                                            <span class="font-semibold text-white" x-text="hover !== null ? pts[hover].expensesFmt : ''"></span>
                                        </div>
                                    @endif
                                    @if ($lineChart['showOrders'])
                                        <div class="flex items-center justify-between gap-4">
                                            <span class="inline-flex items-center gap-1.5 text-[#E5F1E9]">
                                                <span class="h-2 w-2 rounded-full bg-[#168653]"></span>{{ __('Orders') }}
                                            </span>
                                            <span class="font-semibold text-white" x-text="hover !== null ? pts[hover].orders : ''"></span>
                                        </div>
                                    @endif
                                    @if ($metric === 'all')
                                        <div class="pt-1 mt-1 border-t border-white/15 flex items-center justify-between gap-4">
                                            <span class="text-[#A8B2AC]">{{ __('Net') }}</span>
                                            <span class="font-semibold text-[#E5F1E9]" x-text="hover !== null ? pts[hover].netFmt : ''"></span>
                                        </div>
                                    @endif
                                </div>
                            </div>

                            <svg viewBox="0 0 {{ $lineChart['vw'] }} {{ $lineChart['vh'] }}" class="w-full h-[278px] overflow-visible">
                                <defs>
                                    <linearGradient id="kbiGreenArea" x1="0" y1="0" x2="0" y2="1">
                                        <stop offset="0%" stop-color="#168653" stop-opacity="0.20" />
                                        <stop offset="100%" stop-color="#E5F1E9" stop-opacity="0.02" />
                                    </linearGradient>
                                    <linearGradient id="kbiGrayArea" x1="0" y1="0" x2="0" y2="1">
                                        <stop offset="0%" stop-color="#747E78" stop-opacity="0.16" />
                                        <stop offset="100%" stop-color="#F3F5F4" stop-opacity="0.02" />
                                    </linearGradient>
                                </defs>

                                {{-- Horizontal Gridlines & Y-Axis Labels --}}
                                @foreach ($lineChart['yTicks'] as $tick)
                                    <line x1="{{ $lineChart['pad']['left'] }}" x2="{{ $lineChart['vw'] - $lineChart['pad']['right'] }}"
                                          y1="{{ $tick['y'] }}" y2="{{ $tick['y'] }}"
                                          stroke="#E5E9E6" stroke-width="1" stroke-dasharray="3 3" />
                                    <text x="{{ $lineChart['pad']['left'] - 10 }}" y="{{ $tick['y'] + 4 }}" text-anchor="end"
                                          fill="#747E78" font-size="11" class="tabular-nums">{{ $tick['label'] }}</text>
                                @endforeach

                                {{-- Soft Area Fills --}}
                                @if ($lineChart['showRevenue'])
                                    <path d="{{ $lineChart['revArea'] }}" fill="url(#kbiGreenArea)" />
                                @endif
                                @if ($metric === 'expenses')
                                    <path d="{{ $lineChart['expArea'] }}" fill="url(#kbiGrayArea)" />
                                @endif
                                @if ($lineChart['showOrders'])
                                    <path d="{{ $lineChart['ordArea'] }}" fill="url(#kbiGreenArea)" />
                                @endif

                                {{-- Expenses Line (Medium Gray #747E78) --}}
                                @if ($lineChart['showExpenses'])
                                    <path d="{{ $lineChart['expPath'] }}" fill="none" stroke="#747E78" stroke-width="2"
                                          @if ($metric === 'all') stroke-dasharray="5 4" @endif
                                          stroke-linecap="round" stroke-linejoin="round" class="dash-chart-line" />
                                @endif

                                {{-- Revenue Line (Primary Green #168653) --}}
                                @if ($lineChart['showRevenue'])
                                    <path d="{{ $lineChart['revPath'] }}" fill="none" stroke="#168653" stroke-width="2.6"
                                          stroke-linecap="round" stroke-linejoin="round" class="dash-chart-line" />
                                @endif

                                {{-- Orders Line (Primary Green #168653) --}}
                                @if ($lineChart['showOrders'])
                                    <path d="{{ $lineChart['ordPath'] }}" fill="none" stroke="#168653" stroke-width="2.6"
                                          stroke-linecap="round" stroke-linejoin="round" class="dash-chart-line" />
                                @endif

                                {{-- Interactive Per-Point Crosshair, Active Dots & Hit Targets --}}
                                @foreach ($lineChart['points'] as $pt)
                                    <g x-show="hover === {{ $pt['i'] }}" x-cloak>
                                        <line x1="{{ $pt['x'] }}" x2="{{ $pt['x'] }}"
                                              y1="{{ $lineChart['pad']['top'] }}" y2="{{ $lineChart['baselineY'] }}"
                                              stroke="#CFD6D2" stroke-width="1" stroke-dasharray="3 3" />
                                        @if ($lineChart['showExpenses'])
                                            <circle cx="{{ $pt['x'] }}" cy="{{ $pt['expY'] }}" r="4.5"
                                                    fill="#FFFFFF" stroke="#747E78" stroke-width="2.5" />
                                        @endif
                                        @if ($lineChart['showRevenue'])
                                            <circle cx="{{ $pt['x'] }}" cy="{{ $pt['revY'] }}" r="5.5"
                                                    fill="#FFFFFF" stroke="#168653" stroke-width="3" />
                                        @endif
                                        @if ($lineChart['showOrders'])
                                            <circle cx="{{ $pt['x'] }}" cy="{{ $pt['ordY'] }}" r="5.5"
                                                    fill="#FFFFFF" stroke="#168653" stroke-width="3" />
                                        @endif
                                    </g>
                                    @if ($pt['showLabel'])
                                        <text x="{{ $pt['x'] }}" y="{{ $lineChart['vh'] - 6 }}" text-anchor="middle"
                                              fill="#747E78" font-size="11" class="tabular-nums">{{ $pt['label'] }}</text>
                                    @endif
                                    <rect x="{{ $pt['hitX'] }}" y="{{ $lineChart['pad']['top'] }}"
                                          width="{{ $pt['hitW'] }}" height="{{ $lineChart['plotH'] }}"
                                          fill="transparent" class="cursor-pointer"
                                          @mouseenter="hover = {{ $pt['i'] }}" />
                                @endforeach
                            </svg>
                        </div>
                    @endif
                </div>
            </section>

            {{-- Sales by Category Donut Chart (Green & Gray Only) --}}
            <section class="dash-card p-5 sm:p-6 lg:col-span-4 flex flex-col justify-between" aria-labelledby="cat-donut-title">
                <div>
                    <h2 id="cat-donut-title" class="text-[17px] font-semibold text-[#202522]">
                        {{ __('Sales by Category') }}
                    </h2>
                    <p class="text-[13px] text-[#747E78] mt-0.5">
                        {{ __('Share of total revenue by category') }}
                    </p>
                </div>

                <div class="mt-5 flex-1 flex flex-col justify-center" wire:key="donut-{{ $chartKey }}">
                    @if (empty($donutChart['segments']))
                        <div class="h-[250px] rounded-[14px] bg-[#F3F5F4] border border-dashed border-[#E5E9E6] flex flex-col items-center justify-center text-center px-4">
                            <span class="text-[#747E78]">
                                {{ icon_svg('pie-chart', 'h-6 w-6') }}
                            </span>
                            <p class="mt-2.5 text-[14px] font-semibold text-[#202522]">{{ __('No category sales yet') }}</p>
                            <p class="mt-0.5 text-[12.5px] text-[#747E78]">{{ __('Revenue breakdown appears as products sell.') }}</p>
                        </div>
                    @else
                        <div class="flex flex-col items-center gap-5"
                             x-data="{ hover: null, items: @js($categoryChart), totalFmt: @js($categoryTotalFmt) }">
                            <div class="relative h-[184px] w-[184px]" @mouseleave="hover = null">
                                <svg viewBox="0 0 180 180" class="h-full w-full -rotate-90">
                                    <circle cx="90" cy="90" r="{{ $donutChart['radius'] }}" fill="none" stroke="#F3F5F4" stroke-width="{{ $donutChart['strokeWidth'] }}" />
                                    @foreach ($donutChart['segments'] as $seg)
                                        <circle cx="90" cy="90" r="{{ $donutChart['radius'] }}" fill="none"
                                                stroke="{{ $seg['color'] }}"
                                                stroke-width="{{ $donutChart['strokeWidth'] }}"
                                                :stroke-width="hover === {{ $seg['idx'] }} ? {{ $donutChart['strokeWidth'] + 4 }} : {{ $donutChart['strokeWidth'] }}"
                                                stroke-dasharray="{{ $seg['dashArray'] }}"
                                                stroke-dashoffset="{{ $seg['dashOffset'] }}"
                                                stroke-linecap="butt"
                                                class="transition-all duration-150 cursor-pointer"
                                                @mouseenter="hover = {{ $seg['idx'] }}" />
                                    @endforeach
                                </svg>
                                <div class="absolute inset-0 flex flex-col items-center justify-center text-center px-4 pointer-events-none">
                                    <span class="text-[11px] font-medium text-[#747E78] truncate max-w-[100px]"
                                          x-text="hover !== null ? items[hover].name : '{{ __('Total Sales') }}'">{{ __('Total Sales') }}</span>
                                    <span class="text-[18px] font-bold text-[#202522] tabular-nums mt-0.5"
                                          x-text="hover !== null ? items[hover].revenueFmt : totalFmt">{{ $categoryTotalFmt }}</span>
                                    <span x-show="hover !== null" x-cloak class="text-[11.5px] font-semibold text-[#168653] tabular-nums"
                                          x-text="hover !== null ? `${items[hover].percent}%` : ''"></span>
                                </div>
                            </div>

                            <ul class="w-full space-y-2">
                                @foreach ($categoryChart as $idx => $cat)
                                    <li @mouseenter="hover = {{ $idx }}" @mouseleave="hover = null"
                                        :class="hover === {{ $idx }} ? 'bg-[#F0F7F2]' : ''"
                                        class="flex items-center justify-between gap-2 px-2.5 py-1.5 rounded-[9px] transition-colors cursor-default">
                                        <div class="flex items-center gap-2 min-w-0">
                                            <span class="h-2.5 w-2.5 rounded-full shrink-0" style="background: {{ $cat['color'] }}"></span>
                                            <span class="text-[13px] font-medium text-[#202522] truncate">{{ $cat['name'] }}</span>
                                        </div>
                                        <div class="flex items-center gap-2 shrink-0 tabular-nums">
                                            <span class="text-[11.5px] font-semibold text-[#168653] bg-[#E5F1E9] px-1.5 py-0.5 rounded">{{ $cat['percent'] }}%</span>
                                            <span class="text-[13px] font-semibold text-[#202522]">{{ $cat['revenueFmt'] }}</span>
                                        </div>
                                    </li>
                                @endforeach
                            </ul>
                        </div>
                    @endif
                </div>
            </section>
        </div>

        {{-- 4. Bottom Tables Row: Top Selling Products + Recent Orders --}}
        <div class="grid grid-cols-1 xl:grid-cols-12 gap-5 mt-5">
            {{-- A. Top Selling Products Table --}}
            <section class="dash-card overflow-hidden xl:col-span-6" aria-labelledby="top-products-title">
                <div class="px-5 sm:px-6 py-4 flex items-center justify-between gap-3">
                    <div>
                        <h2 id="top-products-title" class="text-[16px] font-semibold text-[#202522]">
                            {{ __('Top Selling Products') }}
                        </h2>
                        <p class="text-[12.5px] text-[#747E78] mt-0.5">{{ __('Best performers by revenue and growth') }}</p>
                    </div>
                    @if ($this->can('products.view'))
                        <a href="{{ route('app.products') }}" wire:navigate class="text-[13px] font-semibold text-[#168653] hover:text-[#126B42] transition-colors">
                            {{ __('View All') }} →
                        </a>
                    @endif
                </div>

                @if (empty($topProducts))
                    <div class="px-6 py-12 text-center border-t border-[#E5E9E6]">
                        <span class="inline-flex text-[#747E78]">
                            {{ icon_svg('package', 'h-6 w-6') }}
                        </span>
                        <p class="mt-2.5 text-[14px] font-semibold text-[#202522]">{{ __('No product sales yet') }}</p>
                        <p class="mt-0.5 text-[12.5px] text-[#747E78]">{{ __('Completed orders will rank your top products here.') }}</p>
                    </div>
                @else
                    <div class="overflow-x-auto">
                        <table class="dash-table">
                            <thead>
                                <tr>
                                    <th>{{ __('Product') }}</th>
                                    <th class="text-right">{{ __('Sold') }}</th>
                                    <th class="text-right">{{ __('Revenue') }}</th>
                                    <th class="text-right">{{ __('Growth') }}</th>
                                </tr>
                            </thead>
                            <tbody>
                                @foreach ($topProducts as $prod)
                                    @php
                                        $g = $prod['growth'];
                                        $gClass = $g['direction'] === 'up' ? 'dash-delta--positive' : ($g['direction'] === 'down' ? 'dash-delta--negative' : 'dash-delta--neutral');
                                    @endphp
                                    <tr>
                                        <td>
                                            <div class="flex items-center gap-3 min-w-0">
                                                @if ($prod['image_url'])
                                                    <img src="{{ $prod['image_url'] }}" alt="" class="h-9 w-9 rounded-[9px] object-cover border border-[#E5E9E6] shrink-0" />
                                                @else
                                                    <span class="h-9 w-9 rounded-[9px] bg-[#F3F5F4] border border-[#E5E9E6] text-[#747E78] flex items-center justify-center shrink-0">
                                                        {{ icon_svg('package', 'h-4 w-4') }}
                                                    </span>
                                                @endif
                                                <span class="font-semibold text-[#202522] truncate max-w-[180px]">{{ $prod['name'] }}</span>
                                            </div>
                                        </td>
                                        <td class="text-right tabular-nums text-[#747E78] font-medium">{{ number_format($prod['qty']) }}</td>
                                        <td class="text-right tabular-nums font-semibold text-[#202522]">{{ $prod['revenueFmt'] }}</td>
                                        <td class="text-right">
                                            <span class="dash-delta {{ $gClass }}">{{ $g['label'] }}</span>
                                        </td>
                                    </tr>
                                @endforeach
                            </tbody>
                        </table>
                    </div>
                @endif
            </section>

            {{-- B. Recent Orders Table --}}
            <section class="dash-card overflow-hidden xl:col-span-6" aria-labelledby="recent-orders-title">
                <div class="px-5 sm:px-6 py-4 flex items-center justify-between gap-3">
                    <div class="flex items-center gap-2 flex-wrap">
                        <h2 id="recent-orders-title" class="text-[16px] font-semibold text-[#202522]">
                            {{ __('Recent Orders') }}
                        </h2>
                        @if ($openOrders > 0)
                            <span class="dash-pill dash-pill--green">
                                {{ trans_choice(':n open|:n open', $openOrders, ['n' => $openOrders]) }}
                            </span>
                        @endif
                    </div>
                    @if ($this->can('orders.view'))
                        <a href="{{ route('app.orders') }}" wire:navigate class="text-[13px] font-semibold text-[#168653] hover:text-[#126B42] transition-colors">
                            {{ __('View All') }} →
                        </a>
                    @endif
                </div>

                @if ($recent->isEmpty())
                    <div class="px-6 py-12 text-center border-t border-[#E5E9E6]">
                        <span class="inline-flex text-[#747E78]">
                            {{ icon_svg('receipt', 'h-6 w-6') }}
                        </span>
                        <p class="mt-2.5 text-[14px] font-semibold text-[#202522]">{{ __('No orders yet') }}</p>
                        <p class="mt-0.5 text-[12.5px] text-[#747E78]">{{ __('Orders from POS, QR menu and online store appear here.') }}</p>
                    </div>
                @else
                    <div class="overflow-x-auto">
                        <table class="dash-table">
                            <thead>
                                <tr>
                                    <th>{{ __('Order ID') }}</th>
                                    <th>{{ __('Customer') }}</th>
                                    <th>{{ __('Date') }}</th>
                                    <th>{{ __('Payment') }}</th>
                                    <th class="text-right">{{ __('Total') }}</th>
                                    <th class="text-right">{{ __('Status') }}</th>
                                </tr>
                            </thead>
                            <tbody>
                                @foreach ($recent as $o)
                                    @php
                                        $primaryPayment = $o->payments->first();
                                        $methodName = $primaryPayment
                                            ? match ($primaryPayment->method) {
                                                'cash' => __('Cash'),
                                                'khqr' => __('KHQR'),
                                                'bank_transfer' => __('KHQR / Bank'),
                                                'card' => __('Card'),
                                                default => ucfirst(str_replace('_', ' ', $primaryPayment->method)),
                                            }
                                            : ($o->payment_status === 'credit' ? __('Credit') : '—');

                                        $customerLabel = $o->customer?->name
                                            ?? ($o->customer_name ?: ($o->table ? __('Table :t', ['t' => $o->table->name]) : __('Walk-in')));

                                        $statusEnum = $o->status instanceof \App\Enums\OrderStatus
                                            ? $o->status
                                            : \App\Enums\OrderStatus::from($o->status);
                                        $pillClass = match ($statusEnum) {
                                            \App\Enums\OrderStatus::Completed, \App\Enums\OrderStatus::Ready, \App\Enums\OrderStatus::Served => 'dash-pill--green',
                                            \App\Enums\OrderStatus::New, \App\Enums\OrderStatus::Accepted, \App\Enums\OrderStatus::Preparing => 'dash-pill--dark',
                                            default => 'dash-pill--gray',
                                        };
                                    @endphp
                                    <tr>
                                        <td class="font-semibold tabular-nums">
                                            <a href="{{ route('app.orders.show', $o) }}" wire:navigate class="text-[#168653] hover:underline underline-offset-4">
                                                {{ $o->displayNumber() }}
                                            </a>
                                        </td>
                                        <td class="font-medium text-[#202522] max-w-[130px] truncate">{{ $customerLabel }}</td>
                                        <td class="text-[#747E78] tabular-nums whitespace-nowrap">{{ local_time($o->created_at, 'd M, H:i') }}</td>
                                        <td class="text-[#747E78] whitespace-nowrap">{{ $methodName }}</td>
                                        <td class="text-right font-semibold tabular-nums text-[#202522]">{{ money($o->total_minor, $o->currency) }}</td>
                                        <td class="text-right"><span class="dash-pill {{ $pillClass }}">{{ $statusEnum->label() }}</span></td>
                                    </tr>
                                @endforeach
                            </tbody>
                        </table>
                    </div>
                @endif
            </section>
        </div>

        {{-- 5. Bottom Overview Row: Inventory Overview + Customer Overview (+ Branches if multi-branch) --}}
        <div class="grid grid-cols-1 lg:grid-cols-12 gap-5 mt-5">
            {{-- C. Inventory Overview --}}
            <section class="dash-card p-5 sm:p-6 {{ $branches ? 'lg:col-span-5' : 'lg:col-span-7' }}" aria-labelledby="inventory-overview-title">
                <div class="flex items-start justify-between gap-3">
                    <div>
                        <h2 id="inventory-overview-title" class="text-[16px] font-semibold text-[#202522]">
                            {{ __('Inventory Overview') }}
                        </h2>
                        <p class="text-[12.5px] text-[#747E78] mt-0.5">{{ __('Live stock availability and valuation') }}</p>
                    </div>
                    @if ($this->can('inventory.view'))
                        <a href="{{ route('app.inventory') }}" wire:navigate class="text-[13px] font-semibold text-[#168653] hover:text-[#126B42] transition-colors">
                            {{ __('Manage Stock') }} →
                        </a>
                    @endif
                </div>

                <div class="mt-4 grid grid-cols-2 sm:grid-cols-5 gap-2.5">
                    <div class="p-3 rounded-[12px] bg-[#F3F5F4] border border-[#E5E9E6]">
                        <p class="text-[11px] font-medium text-[#747E78]">{{ __('Total Products') }}</p>
                        <p class="mt-1.5 text-[20px] font-bold text-[#202522] tabular-nums leading-none">{{ number_format($invOverview['total_products']) }}</p>
                    </div>
                    <div class="p-3 rounded-[12px] bg-[#F0F7F2] border border-[#E5F1E9]">
                        <p class="text-[11px] font-medium text-[#747E78]">{{ __('Available') }}</p>
                        <p class="mt-1.5 text-[20px] font-bold text-[#168653] tabular-nums leading-none">{{ number_format($invOverview['available_stock']) }}</p>
                    </div>
                    <div class="p-3 rounded-[12px] {{ $invOverview['low_stock'] > 0 ? 'bg-[#202522] text-white border-[#202522]' : 'bg-[#F3F5F4] text-[#202522] border-[#E5E9E6]' }} border">
                        <p class="text-[11px] font-medium {{ $invOverview['low_stock'] > 0 ? 'text-[#C7D0CB]' : 'text-[#747E78]' }}">{{ __('Low Stock') }}</p>
                        <p class="mt-1.5 text-[20px] font-bold tabular-nums leading-none">{{ number_format($invOverview['low_stock']) }}</p>
                    </div>
                    <div class="p-3 rounded-[12px] bg-[#F3F5F4] border border-[#E5E9E6]">
                        <p class="text-[11px] font-medium text-[#747E78]">{{ __('Out of Stock') }}</p>
                        <p class="mt-1.5 text-[20px] font-bold text-[#202522] tabular-nums leading-none">{{ number_format($invOverview['out_of_stock']) }}</p>
                    </div>
                    <div class="p-3 rounded-[12px] bg-[#F0F7F2] border border-[#E5F1E9] col-span-2 sm:col-span-1">
                        <p class="text-[11px] font-medium text-[#747E78]">{{ __('Stock Value') }}</p>
                        <p class="mt-1.5 text-[16px] font-bold text-[#168653] tabular-nums leading-tight truncate" title="{{ $invOverview['inventory_value_fmt'] }}">{{ $invOverview['inventory_value_fmt'] }}</p>
                    </div>
                </div>

                @if ($lowStock->isNotEmpty())
                    <div class="mt-4 pt-3.5 border-t border-[#E5E9E6]">
                        <p class="text-[12px] font-semibold uppercase tracking-[0.06em] text-[#747E78] mb-2">{{ __('Attention Needed') }}</p>
                        <ul class="divide-y divide-[#EEF1EF]">
                            @foreach ($lowStock as $v)
                                @php($qty = (int) $v->stock)
                                <li class="py-2 flex items-center justify-between gap-3 text-[13px]">
                                    <span class="font-medium text-[#202522] truncate">{{ $v->label() }}</span>
                                    <div class="flex items-center gap-2 shrink-0 tabular-nums">
                                        <span class="text-[#747E78]">{{ $qty }} / {{ (int) ($v->low_stock_threshold ?? 0) }}</span>
                                        <span class="dash-pill {{ $qty <= 0 ? 'dash-pill--dark' : 'dash-pill--gray' }}">
                                            {{ $qty <= 0 ? __('Out') : __('Low') }}
                                        </span>
                                    </div>
                                </li>
                            @endforeach
                        </ul>
                    </div>
                @else
                    <p class="mt-4 text-[13px] text-[#747E78] flex items-center gap-2">
                        {{ icon_svg('check', 'h-4 w-4 text-[#168653]') }}
                        <span>{{ __('All tracked products are above minimum stock levels.') }}</span>
                    </p>
                @endif
            </section>

            {{-- D. Customer Overview --}}
            <section class="dash-card p-5 sm:p-6 {{ $branches ? 'lg:col-span-4' : 'lg:col-span-5' }} flex flex-col justify-between" aria-labelledby="customer-overview-title">
                <div>
                    <div class="flex items-start justify-between gap-3">
                        <div>
                            <h2 id="customer-overview-title" class="text-[16px] font-semibold text-[#202522]">
                                {{ __('Customer Overview') }}
                            </h2>
                            <p class="text-[12.5px] text-[#747E78] mt-0.5">{{ __('Acquisition and repeat business') }}</p>
                        </div>
                        @if ($this->can('customers.view'))
                            <a href="{{ route('app.customers') }}" wire:navigate class="text-[13px] font-semibold text-[#168653] hover:text-[#126B42] transition-colors">
                                {{ __('View All') }} →
                            </a>
                        @endif
                    </div>

                    <div class="mt-4 grid grid-cols-2 gap-3">
                        <div class="p-3.5 rounded-[12px] bg-[#F3F5F4] border border-[#E5E9E6]">
                            <p class="text-[12px] font-medium text-[#747E78]">{{ __('Total Customers') }}</p>
                            <p class="mt-1.5 text-[22px] font-bold text-[#202522] tabular-nums leading-none">{{ number_format($customers['total']) }}</p>
                        </div>
                        <div class="p-3.5 rounded-[12px] bg-[#F0F7F2] border border-[#E5F1E9]">
                            <p class="text-[12px] font-medium text-[#747E78]">{{ __('New Customers') }}</p>
                            <p class="mt-1.5 text-[22px] font-bold text-[#168653] tabular-nums leading-none">{{ number_format($customers['new']) }}</p>
                        </div>
                        <div class="p-3.5 rounded-[12px] bg-[#F3F5F4] border border-[#E5E9E6]">
                            <p class="text-[12px] font-medium text-[#747E78]">{{ __('Returning') }}</p>
                            <p class="mt-1.5 text-[22px] font-bold text-[#202522] tabular-nums leading-none">{{ number_format($customers['returning']) }}</p>
                        </div>
                        <div class="p-3.5 rounded-[12px] bg-[#F0F7F2] border border-[#E5F1E9]">
                            <p class="text-[12px] font-medium text-[#747E78]">{{ __('Customer Growth') }}</p>
                            <p class="mt-1.5 text-[22px] font-bold text-[#168653] tabular-nums leading-none">{{ $customerGrowth['label'] }}</p>
                        </div>
                    </div>
                </div>

                {{-- Preserved Customer Debt Summary --}}
                <a href="{{ $this->can('debts.manage') ? route('app.debts') : '#' }}" wire:navigate
                   class="mt-4 p-3.5 rounded-[12px] border border-[#E5E9E6] hover:border-[#168653] bg-[#F8FAF9] flex items-center justify-between gap-3 transition-colors">
                    <div>
                        <p class="text-[12px] font-medium text-[#747E78]">{{ __('Customers owe you') }}</p>
                        <p class="mt-0.5 text-[17px] font-bold text-[#202522] tabular-nums">{{ money($debts['outstanding']) }}</p>
                        <p class="text-[11.5px] text-[#747E78]">
                            {{ trans_choice(':n customer|:n customers', $debts['customers'], ['n' => $debts['customers']]) }}
                            @if ($debts['overdue'] > 0)
                                · <span class="font-semibold text-[#202522]">{{ __(':amount overdue', ['amount' => money($debts['overdue'])]) }}</span>
                            @endif
                        </p>
                    </div>
                    {{ icon_svg('chevron-right', 'h-4 w-4 text-[#747E78] shrink-0') }}
                </a>
            </section>

            {{-- Branches Breakdown (preserved for multi-branch accounts) --}}
            @if ($branches)
                <section class="dash-card p-5 sm:p-6 lg:col-span-3" aria-labelledby="branch-title">
                    <h2 id="branch-title" class="text-[16px] font-semibold text-[#202522]">{{ __('Branches') }}</h2>
                    <p class="text-[12.5px] text-[#747E78] mt-0.5">{{ __('Sales by location') }}</p>
                    @php($maxB = max(1, collect($branches)->max('revenue')))
                    <div class="mt-4 space-y-3.5">
                        @foreach ($branches as $row)
                            <div>
                                <div class="flex justify-between text-[13px]">
                                    <span class="font-medium text-[#202522] truncate">{{ $row['branch'] }}</span>
                                    <span class="tabular-nums font-semibold text-[#202522]">{{ money($row['revenue']) }}</span>
                                </div>
                                <div class="mt-1.5 h-2 rounded-full bg-[#F3F5F4] overflow-hidden">
                                    <div class="h-full bg-[#168653] rounded-full" style="width: {{ max(3, $row['revenue'] / $maxB * 100) }}%"></div>
                                </div>
                            </div>
                        @endforeach
                    </div>
                </section>
            @endif
        </div>

    </div>
</div>
