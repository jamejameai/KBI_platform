@php
    $fmt = fn (int $m) => \App\Support\Money::format($m, $currency);
    $exportBase = [
        'period' => $period,
        'from' => $period === 'custom' ? $from : null,
        'to' => $period === 'custom' ? $to : null,
    ];
    $hasTxFilters = $txSearch !== '' || $txStatus !== 'all' || $txMethod !== 'all';
    $methodLabels = [
        'cash' => __('Cash'),
        'khqr' => 'KHQR',
        'aba' => 'ABA',
        'card' => __('Card'),
        'credit' => __('Credit'),
        'bank_transfer' => __('Bank Transfer'),
    ];
    $statusLabels = [
        'completed' => __('Completed'),
        'new' => __('New'),
        'accepted' => __('Accepted'),
        'preparing' => __('Preparing'),
        'ready' => __('Ready'),
        'served' => __('Served'),
        'cancelled' => __('Cancelled'),
        'rejected' => __('Rejected'),
    ];
@endphp

<div class="rep-page">
    {{-- A. PAGE HEADER --}}
    <header class="rep-header">
        <div>
            <h1 class="rep-title">{{ __('Analytics & Reports') }}</h1>
            <p class="rep-subtitle">
                <span>{{ __('Monitor business performance and financial activities.') }}</span>
                <span class="rep-range-sep" aria-hidden="true">·</span>
                <span class="rep-range-text">{{ $activeRangeLabel }}</span>
            </p>
        </div>

        <div class="rep-controls no-print">
            {{-- Date Filter Dropdown --}}
            <div class="rep-select-wrap">
                <span class="rep-select-icon" aria-hidden="true">{!! icon_svg('calendar', 'h-4 w-4') !!}</span>
                <select wire:model.live="period" class="rep-select" aria-label="{{ __('Report period') }}">
                    @foreach($periodLabels as $key => $label)
                        <option value="{{ $key }}">{{ $label }}</option>
                    @endforeach
                </select>
            </div>

            @if($period === 'custom')
                <div class="rep-custom-dates">
                    <input type="date" wire:model.live="from" class="rep-date-input" aria-label="{{ __('Start date') }}">
                    <span class="text-xs text-[#858D87]">–</span>
                    <input type="date" wire:model.live="to" class="rep-date-input" aria-label="{{ __('End date') }}">
                </div>
            @endif

            {{-- H. Report Export Menu --}}
            @if($canExport)
                <div class="rep-export-wrap" x-data="{ open: false }" @click.outside="open = false" @keydown.escape.window="open = false">
                    <button type="button" class="rep-btn-primary" @click="open = !open" :aria-expanded="open">
                        {!! icon_svg('download', 'h-4 w-4') !!}
                        <span>{{ __('Export Report') }}</span>
                        {!! icon_svg('chevron-down', 'h-3.5 w-3.5') !!}
                    </button>

                    <div x-show="open" x-cloak x-transition.opacity.duration.120ms class="rep-dropdown" role="menu">
                        <div class="rep-dropdown-group">{{ __('Full Report') }}</div>
                        <button type="button" class="rep-dropdown-item" @click="open = false; window.print()" role="menuitem">
                            <span class="rep-dropdown-item-left">
                                {!! icon_svg('printer', 'h-4 w-4') !!}
                                <span>{{ __('Export PDF') }}</span>
                            </span>
                            <span class="rep-dropdown-tag">PDF</span>
                        </button>
                        <a href="{{ route('app.reports.export', array_filter([...$exportBase, 'format' => 'excel', 'scope' => 'full'])) }}"
                           class="rep-dropdown-item" @click="open = false" role="menuitem">
                            <span class="rep-dropdown-item-left">
                                {!! icon_svg('file-text', 'h-4 w-4') !!}
                                <span>{{ __('Export Excel') }}</span>
                            </span>
                            <span class="rep-dropdown-tag">XLS</span>
                        </a>
                        <a href="{{ route('app.reports.export', array_filter([...$exportBase, 'format' => 'csv', 'scope' => 'full'])) }}"
                           class="rep-dropdown-item" @click="open = false" role="menuitem">
                            <span class="rep-dropdown-item-left">
                                {!! icon_svg('download', 'h-4 w-4') !!}
                                <span>{{ __('Full Report CSV') }}</span>
                            </span>
                            <span class="rep-dropdown-tag">CSV</span>
                        </a>

                        <div class="rep-dropdown-divider"></div>
                        <div class="rep-dropdown-group">{{ __('Focused Exports') }}</div>

                        <a href="{{ route('app.reports.export', array_filter([...$exportBase, 'format' => 'excel', 'scope' => 'financial'])) }}"
                           class="rep-dropdown-item" @click="open = false" role="menuitem">
                            <span class="rep-dropdown-item-left">
                                {!! icon_svg('landmark', 'h-4 w-4') !!}
                                <span>{{ __('Financial Summary') }}</span>
                            </span>
                            <span class="rep-dropdown-tag">XLS</span>
                        </a>
                        <a href="{{ route('app.reports.export', array_filter([...$exportBase, 'format' => 'excel', 'scope' => 'sales'])) }}"
                           class="rep-dropdown-item" @click="open = false" role="menuitem">
                            <span class="rep-dropdown-item-left">
                                {!! icon_svg('bar-chart-3', 'h-4 w-4') !!}
                                <span>{{ __('Sales Performance') }}</span>
                            </span>
                            <span class="rep-dropdown-tag">XLS</span>
                        </a>
                    </div>
                </div>
            @endif
        </div>
    </header>

    {{-- B. FINANCIAL OVERVIEW CARDS --}}
    <section class="rep-kpi-grid" aria-label="{{ __('Financial Overview') }}">
        {{-- 1. Net Revenue --}}
        <article class="rep-kpi-card">
            <div>
                <div class="rep-kpi-top">
                    <span class="rep-kpi-label">{{ __('Net Revenue') }}</span>
                    <span class="rep-kpi-icon" aria-hidden="true">{!! icon_svg('dollar-sign', 'h-[18px] w-[18px]') !!}</span>
                </div>
                <div class="rep-kpi-value rep-kpi-value--green">{{ $fmt($summary['net_revenue']) }}</div>
            </div>
            <div class="rep-kpi-foot">
                <span>{{ __('Prev') }}: {{ $fmt($prevSummary['net_revenue']) }}</span>
                @if($deltas['net_revenue']['available'])
                    <span class="rep-delta {{ $deltas['net_revenue']['direction'] === 'up' ? 'rep-delta--positive' : 'rep-delta--neutral' }}">
                        @if($deltas['net_revenue']['direction'] === 'up')
                            {!! icon_svg('trending-up', 'h-3.5 w-3.5') !!}
                        @elseif($deltas['net_revenue']['direction'] === 'down')
                            {!! icon_svg('trending-down', 'h-3.5 w-3.5') !!}
                        @endif
                        <span>{{ $deltas['net_revenue']['label'] }}</span>
                    </span>
                @endif
            </div>
        </article>

        {{-- 2. Gross Profit --}}
        <article class="rep-kpi-card">
            <div>
                <div class="rep-kpi-top">
                    <span class="rep-kpi-label">{{ __('Gross Profit') }}</span>
                    <span class="rep-kpi-icon" aria-hidden="true">{!! icon_svg('trending-up', 'h-[18px] w-[18px]') !!}</span>
                </div>
                <div class="rep-kpi-value {{ $summary['gross_profit'] > 0 ? 'rep-kpi-value--green' : '' }}">{{ $fmt($summary['gross_profit']) }}</div>
            </div>
            <div class="rep-kpi-foot">
                <span>{{ __('Prev') }}: {{ $fmt($prevSummary['gross_profit']) }}</span>
                @if($deltas['gross_profit']['available'])
                    <span class="rep-delta {{ $deltas['gross_profit']['direction'] === 'up' ? 'rep-delta--positive' : 'rep-delta--neutral' }}">
                        @if($deltas['gross_profit']['direction'] === 'up')
                            {!! icon_svg('trending-up', 'h-3.5 w-3.5') !!}
                        @elseif($deltas['gross_profit']['direction'] === 'down')
                            {!! icon_svg('trending-down', 'h-3.5 w-3.5') !!}
                        @endif
                        <span>{{ $deltas['gross_profit']['label'] }}</span>
                    </span>
                @endif
            </div>
        </article>

        {{-- 3. Total Expenses --}}
        <article class="rep-kpi-card">
            <div>
                <div class="rep-kpi-top">
                    <span class="rep-kpi-label">{{ __('Total Expenses') }}</span>
                    <span class="rep-kpi-icon rep-kpi-icon--muted" aria-hidden="true">{!! icon_svg('wallet', 'h-[18px] w-[18px]') !!}</span>
                </div>
                <div class="rep-kpi-value">{{ $fmt($summary['expenses']) }}</div>
            </div>
            <div class="rep-kpi-foot">
                <span>{{ __('Prev') }}: {{ $fmt($prevSummary['expenses']) }}</span>
                @if($deltas['expenses']['available'])
                    <span class="rep-delta {{ $deltas['expenses']['direction'] === 'down' ? 'rep-delta--positive' : 'rep-delta--neutral' }}">
                        @if($deltas['expenses']['direction'] === 'up')
                            {!! icon_svg('trending-up', 'h-3.5 w-3.5') !!}
                        @elseif($deltas['expenses']['direction'] === 'down')
                            {!! icon_svg('trending-down', 'h-3.5 w-3.5') !!}
                        @endif
                        <span>{{ $deltas['expenses']['label'] }}</span>
                    </span>
                @endif
            </div>
        </article>

        {{-- 4. Total Orders --}}
        <article class="rep-kpi-card">
            <div>
                <div class="rep-kpi-top">
                    <span class="rep-kpi-label">{{ __('Total Orders') }}</span>
                    <span class="rep-kpi-icon rep-kpi-icon--muted" aria-hidden="true">{!! icon_svg('shopping-cart', 'h-[18px] w-[18px]') !!}</span>
                </div>
                <div class="rep-kpi-value">{{ number_format($summary['orders']) }}</div>
            </div>
            <div class="rep-kpi-foot">
                <span>{{ __('Prev') }}: {{ number_format($prevSummary['orders']) }}</span>
                @if($deltas['orders']['available'])
                    <span class="rep-delta {{ $deltas['orders']['direction'] === 'up' ? 'rep-delta--positive' : 'rep-delta--neutral' }}">
                        @if($deltas['orders']['direction'] === 'up')
                            {!! icon_svg('trending-up', 'h-3.5 w-3.5') !!}
                        @elseif($deltas['orders']['direction'] === 'down')
                            {!! icon_svg('trending-down', 'h-3.5 w-3.5') !!}
                        @endif
                        <span>{{ $deltas['orders']['label'] }}</span>
                    </span>
                @endif
            </div>
        </article>
    </section>

    {{-- C. REVENUE & EXPENSES ANALYTICS --}}
    <section class="rep-card" aria-label="{{ __('Revenue & Expenses Analytics') }}">
        <div class="rep-card-head">
            <div>
                <h2 class="rep-card-title">{{ __('Revenue & Expenses Analytics') }}</h2>
                <div class="rep-legend">
                    <span class="rep-legend-item">
                        <span class="rep-legend-dot rep-legend-dot--green"></span>
                        <span>{{ __('Revenue') }}</span>
                    </span>
                    <span class="rep-legend-item">
                        <span class="rep-legend-dot rep-legend-dot--gray"></span>
                        <span>{{ __('Expenses') }}</span>
                    </span>
                </div>
            </div>

            <div class="rep-chart-toolbar no-print">
                <div class="rep-seg" role="tablist" aria-label="{{ __('Chart type') }}">
                    <button type="button" wire:click="setChartType('bar')"
                            class="rep-seg-btn {{ $chartType === 'bar' ? 'is-active' : '' }}"
                            aria-selected="{{ $chartType === 'bar' ? 'true' : 'false' }}">
                        {!! icon_svg('bar-chart-3', 'h-3.5 w-3.5') !!}
                        <span>{{ __('Bar') }}</span>
                    </button>
                    <button type="button" wire:click="setChartType('line')"
                            class="rep-seg-btn {{ $chartType === 'line' ? 'is-active' : '' }}"
                            aria-selected="{{ $chartType === 'line' ? 'true' : 'false' }}">
                        {!! icon_svg('activity', 'h-3.5 w-3.5') !!}
                        <span>{{ __('Line') }}</span>
                    </button>
                </div>

                <div class="rep-seg" role="tablist" aria-label="{{ __('Chart interval') }}">
                    @foreach(['daily' => __('Daily'), 'weekly' => __('Weekly'), 'monthly' => __('Monthly'), 'yearly' => __('Yearly')] as $gKey => $gLabel)
                        <button type="button" wire:click="setGranularity('{{ $gKey }}')"
                                class="rep-seg-btn {{ $granularity === $gKey ? 'is-active' : '' }}"
                                aria-selected="{{ $granularity === $gKey ? 'true' : 'false' }}">
                            {{ $gLabel }}
                        </button>
                    @endforeach
                </div>
            </div>
        </div>

        <div class="rep-chart-box" wire:loading.class="is-loading" wire:target="period,from,to,granularity,chartType"
             wire:key="rep-chart-{{ $period }}-{{ $granularity }}-{{ $chartType }}-{{ md5($from.$to) }}"
             x-data="{
                 hover: null,
                 mode: @js($chartType),
                 pts: @js($chart['points']),
                 get active() { return this.hover !== null ? this.pts[this.hover] : null; },
                 get posClass() {
                     if (!this.active) return '';
                     const pct = this.mode === 'bar' ? this.active.pctBar : this.active.pctLine;
                     if (pct < 22) return 'rep-chart-tooltip--left';
                     if (pct > 78) return 'rep-chart-tooltip--right';
                     return '';
                 },
                 get posLeft() {
                     if (!this.active) return '50%';
                     const pct = this.mode === 'bar' ? this.active.pctBar : this.active.pctLine;
                     return pct + '%';
                 }
             }"
             @mouseleave="hover = null">

            @if($chart['hasData'] && count($chart['points']) > 0)
                <svg class="rep-chart-svg" viewBox="0 0 {{ $chart['vw'] }} {{ $chart['vh'] }}" preserveAspectRatio="xMidYMid meet" role="img" aria-label="{{ __('Revenue and expenses comparison chart') }}">
                    <defs>
                        <linearGradient id="repRevAreaGrad" x1="0" y1="0" x2="0" y2="1">
                            <stop offset="0%" stop-color="#278653" stop-opacity="0.16" />
                            <stop offset="100%" stop-color="#278653" stop-opacity="0.01" />
                        </linearGradient>
                    </defs>

                    {{-- Horizontal gridlines + Y-axis labels --}}
                    @foreach($chart['yTicks'] as $tick)
                        <line x1="{{ $chart['pad']['left'] }}" x2="{{ $chart['vw'] - $chart['pad']['right'] }}"
                              y1="{{ $tick['y'] }}" y2="{{ $tick['y'] }}" class="rep-chart-grid" />
                        <text x="{{ $chart['pad']['left'] - 10 }}" y="{{ $tick['y'] + 4 }}" text-anchor="end" class="rep-chart-axis-text">
                            {{ $tick['label'] }}
                        </text>
                    @endforeach

                    @if($chartType === 'bar')
                        {{-- Grouped Bar Chart --}}
                        @foreach($chart['points'] as $p)
                            <g x-show="hover === {{ $p['index'] }}" x-cloak>
                                <rect x="{{ $p['hitX'] }}" y="{{ $chart['pad']['top'] }}"
                                      width="{{ $p['hitW'] }}" height="{{ $chart['baselineY'] - $chart['pad']['top'] }}"
                                      fill="#F8FAF9" rx="6" />
                            </g>

                            @if($p['revBarH'] > 0)
                                <rect x="{{ $p['revBarX'] }}" y="{{ $p['revBarY'] }}"
                                      width="{{ $p['barW'] }}" height="{{ $p['revBarH'] }}"
                                      rx="3" fill="#278653" />
                            @endif

                            @if($p['expBarH'] > 0)
                                <rect x="{{ $p['expBarX'] }}" y="{{ $p['expBarY'] }}"
                                      width="{{ $p['barW'] }}" height="{{ $p['expBarH'] }}"
                                      rx="3" fill="#A3AAA5" />
                            @endif

                            @if($p['showX'])
                                <text x="{{ $p['cx'] }}" y="{{ $chart['vh'] - 10 }}" text-anchor="middle" class="rep-chart-axis-text">
                                    {{ $p['shortLabel'] }}
                                </text>
                            @endif
                        @endforeach
                    @else
                        {{-- Smooth Line Chart --}}
                        @if($chart['revAreaPath'])
                            <path d="{{ $chart['revAreaPath'] }}" fill="url(#repRevAreaGrad)" />
                        @endif
                        @if($chart['expLinePath'])
                            <path d="{{ $chart['expLinePath'] }}" fill="none" stroke="#A3AAA5" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" stroke-dasharray="5 4" />
                        @endif
                        @if($chart['revLinePath'])
                            <path d="{{ $chart['revLinePath'] }}" fill="none" stroke="#278653" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round" />
                        @endif

                        @foreach($chart['points'] as $p)
                            <g x-show="hover === {{ $p['index'] }}" x-cloak>
                                <line x1="{{ $p['lx'] }}" x2="{{ $p['lx'] }}"
                                      y1="{{ $chart['pad']['top'] }}" y2="{{ $chart['baselineY'] }}"
                                      stroke="#E7EBE8" stroke-width="1.5" stroke-dasharray="3 3" />
                                <circle cx="{{ $p['lx'] }}" cy="{{ $p['expY'] }}" r="4.5" fill="#FFFFFF" stroke="#A3AAA5" stroke-width="2.2" />
                                <circle cx="{{ $p['lx'] }}" cy="{{ $p['revY'] }}" r="5" fill="#FFFFFF" stroke="#278653" stroke-width="2.6" />
                            </g>

                            @if($p['showX'])
                                <text x="{{ $p['lx'] }}" y="{{ $chart['vh'] - 10 }}" text-anchor="middle" class="rep-chart-axis-text">
                                    {{ $p['shortLabel'] }}
                                </text>
                            @endif
                        @endforeach
                    @endif

                    {{-- Invisible Hover Columns --}}
                    @foreach($chart['points'] as $p)
                        <rect x="{{ $p['hitX'] }}" y="{{ $chart['pad']['top'] }}"
                              width="{{ $p['hitW'] }}" height="{{ $chart['baselineY'] - $chart['pad']['top'] }}"
                              fill="transparent" style="cursor: pointer;"
                              @mouseenter="hover = {{ $p['index'] }}"
                              @click="hover = {{ $p['index'] }}" />
                    @endforeach
                </svg>

                {{-- Interactive Tooltip --}}
                <div x-show="active" x-cloak class="rep-chart-tooltip" :class="posClass" :style="`left: ${posLeft}`">
                    <div class="rep-tt-date" x-text="active?.label"></div>
                    <div class="rep-tt-row">
                        <span class="rep-tt-label"><span class="rep-legend-dot rep-legend-dot--green"></span>{{ __('Revenue') }}</span>
                        <span class="rep-tt-val rep-tt-val--green" x-text="active?.revenueFmt"></span>
                    </div>
                    <div class="rep-tt-row">
                        <span class="rep-tt-label"><span class="rep-legend-dot rep-legend-dot--gray"></span>{{ __('Expenses') }}</span>
                        <span class="rep-tt-val" x-text="active?.expensesFmt"></span>
                    </div>
                    <div class="rep-tt-row">
                        <span class="rep-tt-label">{{ __('Orders') }}</span>
                        <span class="rep-tt-val" x-text="active?.orders"></span>
                    </div>
                </div>
            @else
                <div class="rep-empty">
                    {!! icon_svg('bar-chart-3', 'h-8 w-8') !!}
                    <div>{{ __('No revenue or expense activity recorded for this period.') }}</div>
                </div>
            @endif
        </div>
    </section>

    {{-- D. PROFIT & LOSS REPORT + E. CASH FLOW REPORT --}}
    <div class="rep-two-col">
        {{-- D. Profit & Loss Report --}}
        <section class="rep-card" aria-label="{{ __('Profit & Loss Report') }}">
            <div class="rep-card-head">
                <div>
                    <h2 class="rep-card-title">{{ __('Profit & Loss Report') }}</h2>
                    <p class="rep-card-sub">{{ __('Cash-basis operating statement (excl. tax)') }}</p>
                </div>
                <span class="text-[#858D87]" aria-hidden="true">{!! icon_svg('file-text', 'h-[18px] w-[18px]') !!}</span>
            </div>

            <div class="rep-stmt">
                <div class="rep-stmt-row">
                    <div class="rep-stmt-label">
                        <span>{{ __('Total Revenue') }}</span>
                        @if($summary['discounts'] > 0 || $summary['tax'] > 0)
                            <span class="rep-stmt-note">
                                {{ __('Gross sales') }} {{ $fmt($summary['gross_sales']) }}
                                @if($summary['tax'] > 0) · {{ __('Tax') }} {{ $fmt($summary['tax']) }} @endif
                                @if($summary['discounts'] > 0) · {{ __('Discounts') }} {{ $fmt($summary['discounts']) }} @endif
                            </span>
                        @endif
                    </div>
                    <span class="rep-stmt-val">{{ $fmt($summary['revenue']) }}</span>
                </div>

                @if($summary['refunds'] > 0)
                    <div class="rep-stmt-row rep-stmt-row--sub">
                        <span>{{ __('Less: Refunds') }}</span>
                        <span class="rep-stmt-val rep-stmt-val--muted">−{{ $fmt($summary['refunds']) }}</span>
                    </div>
                    <div class="rep-stmt-row">
                        <span class="rep-stmt-label font-medium">{{ __('Net Revenue') }}</span>
                        <span class="rep-stmt-val">{{ $fmt($summary['net_revenue']) }}</span>
                    </div>
                @endif

                <div class="rep-stmt-row">
                    <span class="rep-stmt-label">{{ __('Cost of Goods Sold') }}</span>
                    <span class="rep-stmt-val rep-stmt-val--muted">−{{ $fmt($summary['cogs']) }}</span>
                </div>

                <div class="rep-stmt-row rep-stmt-row--subtotal">
                    <span class="rep-stmt-label">{{ __('Gross Profit') }}</span>
                    <span class="rep-stmt-val {{ $summary['gross_profit'] > 0 ? 'rep-stmt-val--green' : '' }}">
                        {{ $fmt($summary['gross_profit']) }}
                    </span>
                </div>

                <div class="rep-stmt-row">
                    <span class="rep-stmt-label">{{ __('Operating Expenses') }}</span>
                    <span class="rep-stmt-val rep-stmt-val--muted">−{{ $fmt($summary['expenses']) }}</span>
                </div>
            </div>

            <div class="rep-margin-pills">
                <div class="rep-margin-box">
                    <span class="rep-margin-label">{{ __('Gross Profit Margin') }}</span>
                    <span class="rep-margin-val {{ $grossMargin > 0 ? 'rep-margin-val--green' : '' }}">
                        {{ number_format($grossMargin, 1) }}%
                    </span>
                </div>
                <div class="rep-margin-box">
                    <span class="rep-margin-label">{{ __('Net Profit Margin') }}</span>
                    <span class="rep-margin-val {{ $netMargin > 0 ? 'rep-margin-val--green' : '' }}">
                        {{ number_format($netMargin, 1) }}%
                    </span>
                </div>
            </div>

            @if($summary['cost_data_incomplete'])
                <div class="rep-notice">
                    {!! icon_svg('info', 'h-4 w-4') !!}
                    <span>{{ __('Some sold items have no unit cost recorded yet, so gross and net profit estimates may appear higher than actual.') }}</span>
                </div>
            @endif

            <div class="rep-stmt-row rep-stmt-row--total" style="margin-top: 16px;">
                <div class="rep-stmt-label">
                    <span>{{ $summary['net_profit'] >= 0 ? __('Net Profit') : __('Net Loss') }}</span>
                    <span class="rep-stmt-note">{{ __('Estimated for selected period') }}</span>
                </div>
                <span class="rep-stmt-val {{ $summary['net_profit'] > 0 ? 'rep-stmt-val--green' : 'rep-stmt-val--muted' }}" style="font-size: 18px;">
                    {{ $fmt($summary['net_profit']) }}
                </span>
            </div>
        </section>

        {{-- E. Cash Flow Report --}}
        <section class="rep-card" aria-label="{{ __('Cash Flow Report') }}">
            <div class="rep-card-head">
                <div>
                    <h2 class="rep-card-title">{{ __('Cash Flow Report') }}</h2>
                    <p class="rep-card-sub">{{ __('Actual money movement from ledger & cash drawer') }}</p>
                </div>
                <span class="text-[#858D87]" aria-hidden="true">{!! icon_svg('arrow-left-right', 'h-[18px] w-[18px]') !!}</span>
            </div>

            <div class="rep-stmt">
                <div class="rep-stmt-row">
                    <span class="rep-stmt-label">{{ __('Opening Cash Balance') }}</span>
                    <span class="rep-stmt-val">{{ $fmt($cashFlow['opening_balance']) }}</span>
                </div>
                <div class="rep-stmt-row">
                    <span class="rep-stmt-label">{{ __('Cash Inflow') }}</span>
                    <span class="rep-stmt-val rep-stmt-val--green">+{{ $fmt($cashFlow['cash_inflow']) }}</span>
                </div>
                <div class="rep-stmt-row">
                    <span class="rep-stmt-label">{{ __('Cash Outflow') }}</span>
                    <span class="rep-stmt-val rep-stmt-val--muted">−{{ $fmt($cashFlow['cash_outflow']) }}</span>
                </div>
                <div class="rep-stmt-row rep-stmt-row--sub">
                    <span>{{ __('Cash Withdrawals (Drawer payouts)') }}</span>
                    <span class="rep-stmt-val rep-stmt-val--muted">{{ $fmt($cashFlow['cash_withdrawals']) }}</span>
                </div>
            </div>

            {{-- Visual Inflow vs Outflow Comparison --}}
            <div class="rep-cf-compare">
                <div class="rep-cf-compare-head">
                    <span>{{ __('Cash Inflow vs. Cash Outflow') }}</span>
                    <span class="{{ $cashFlow['net_cash_flow'] >= 0 ? 'text-[#176B43]' : 'text-[#858D87]' }}">
                        {{ __('Net') }}: {{ $cashFlow['net_cash_flow'] >= 0 ? '+' : '' }}{{ $fmt($cashFlow['net_cash_flow']) }}
                    </span>
                </div>
                <div class="rep-cf-track" role="img" aria-label="{{ __('Cash inflow and outflow ratio') }}">
                    <div class="rep-cf-bar-in" style="width: {{ $cashFlow['inflow_pct'] }}%;"></div>
                    <div class="rep-cf-bar-out" style="width: {{ $cashFlow['outflow_pct'] }}%;"></div>
                </div>
                <div class="rep-cf-meta">
                    <span class="inline-flex items-center gap-1.5">
                        <span class="rep-legend-dot rep-legend-dot--green"></span>
                        {{ __('Inflow') }}: <strong>{{ number_format($cashFlow['inflow_pct'], 1) }}%</strong>
                    </span>
                    <span class="inline-flex items-center gap-1.5">
                        <span class="rep-legend-dot rep-legend-dot--gray"></span>
                        {{ __('Outflow') }}: <strong>{{ number_format($cashFlow['outflow_pct'], 1) }}%</strong>
                    </span>
                </div>
            </div>

            {{-- Payment Methods & Receivables Snapshot --}}
            <div class="rep-sub-split">
                <div>
                    <h3 class="rep-mini-heading">{{ __('Payment Methods') }}</h3>
                    @if(count($methods) > 0)
                        <div class="rep-mini-list">
                            @foreach($methods as $m)
                                <div class="rep-mini-row">
                                    <span class="text-[#858D87]">{{ $methodLabels[$m['method']] ?? strtoupper($m['method']) }} ({{ $m['count'] }})</span>
                                    <span class="font-semibold text-[#252B27]">{{ $fmt($m['total']) }}</span>
                                </div>
                            @endforeach
                        </div>
                    @else
                        <div class="text-xs text-[#858D87]">{{ __('No verified payments yet.') }}</div>
                    @endif
                </div>
                <div>
                    <h3 class="rep-mini-heading">{{ __('Customer Credit') }}</h3>
                    <div class="rep-mini-list">
                        <div class="rep-mini-row">
                            <span class="text-[#858D87]">{{ __('Outstanding') }}</span>
                            <span class="font-semibold text-[#252B27]">{{ $fmt($debts['outstanding']) }}</span>
                        </div>
                        <div class="rep-mini-row">
                            <span class="text-[#858D87]">{{ __('Open accounts') }}</span>
                            <span class="font-semibold text-[#252B27]">{{ $debts['customers'] }}</span>
                        </div>
                        @if($debts['overdue'] > 0)
                            <div class="rep-mini-row">
                                <span class="text-[#858D87]">{{ __('Overdue') }}</span>
                                <span class="font-semibold text-[#252B27]">{{ $fmt($debts['overdue']) }}</span>
                            </div>
                        @endif
                    </div>
                </div>
            </div>

            <div class="rep-stmt-row rep-stmt-row--total" style="margin-top: 16px;">
                <div class="rep-stmt-label">
                    <span>{{ __('Closing Cash Balance') }}</span>
                    <span class="rep-stmt-note">{{ __('Opening + Inflow − Outflow') }}</span>
                </div>
                <span class="rep-stmt-val {{ $cashFlow['closing_balance'] > 0 ? 'rep-stmt-val--green' : '' }}" style="font-size: 18px;">
                    {{ $fmt($cashFlow['closing_balance']) }}
                </span>
            </div>
        </section>
    </div>

    {{-- F. SALES PERFORMANCE --}}
    <section class="rep-card" aria-label="{{ __('Sales Performance') }}">
        <div class="rep-card-head">
            <div>
                <h2 class="rep-card-title">{{ __('Sales Performance') }}</h2>
                <p class="rep-card-sub">{{ __('Order efficiency, sales trend, and product rankings') }}</p>
            </div>

            <div class="rep-seg no-print" role="tablist" aria-label="{{ __('Product ranking metric') }}">
                @foreach(['revenue' => __('Revenue'), 'quantity' => __('Quantity'), 'profit' => __('Profit')] as $rk => $rl)
                    <button type="button" wire:click="setRank('{{ $rk }}')"
                            class="rep-seg-btn {{ $rank === $rk ? 'is-active' : '' }}"
                            aria-selected="{{ $rank === $rk ? 'true' : 'false' }}">
                        {{ $rl }}
                    </button>
                @endforeach
            </div>
        </div>

        {{-- 3 Summary Metrics --}}
        <div class="rep-sales-strip">
            <div class="rep-sales-stat">
                <div class="rep-sales-stat-label">{{ __('Total Sales') }}</div>
                <div class="rep-sales-stat-val rep-sales-stat-val--green">{{ $fmt($summary['net_revenue']) }}</div>
            </div>
            <div class="rep-sales-stat">
                <div class="rep-sales-stat-label">{{ __('Total Orders') }}</div>
                <div class="rep-sales-stat-val">{{ number_format($summary['orders']) }}</div>
            </div>
            <div class="rep-sales-stat">
                <div class="rep-sales-stat-label">{{ __('Average Order Value') }}</div>
                <div class="rep-sales-stat-val">{{ $fmt($summary['avg_order']) }}</div>
            </div>
        </div>

        <div class="rep-sales-grid">
            {{-- Best-Selling Products & Ranking --}}
            <div>
                <h3 class="rep-mini-heading">{{ __('Best-Selling Products & Product Ranking') }}</h3>
                @if(count($topProducts) > 0)
                    <div class="rep-rank-list">
                        @foreach($topProducts as $idx => $p)
                            <div class="rep-rank-item">
                                <div class="rep-rank-top">
                                    <span class="rep-rank-name">
                                        <span class="rep-rank-idx">{{ $idx + 1 }}.</span>
                                        <span class="truncate">{{ $p['name'] }}</span>
                                    </span>
                                    <span class="rep-rank-metrics">
                                        <span class="text-[#858D87]">{{ number_format($p['qty']) }} {{ __('sold') }}</span>
                                        <span class="font-semibold text-[#176B43]">
                                            @if($rank === 'profit')
                                                {{ $fmt($p['profit']) }}
                                            @elseif($rank === 'quantity')
                                                {{ $fmt($p['revenue']) }}
                                            @else
                                                {{ $fmt($p['revenue']) }}
                                            @endif
                                        </span>
                                    </span>
                                </div>
                                <div class="rep-rank-bar-bg">
                                    <div class="rep-rank-bar-fill" style="width: {{ $p['bar_pct'] }}%;"></div>
                                </div>
                            </div>
                        @endforeach
                    </div>
                @else
                    <div class="rep-empty">
                        {!! icon_svg('package', 'h-7 w-7') !!}
                        <div>{{ __('No product sales recorded in this period.') }}</div>
                    </div>
                @endif
            </div>

            {{-- Sales Trends + Expenses by Category + Branches --}}
            <div class="flex flex-col gap-5">
                <div>
                    <h3 class="rep-mini-heading">{{ __('Sales Trends') }}</h3>
                    @if(count($salesTrendMini) > 0 && collect($salesTrendMini)->sum('revenue') > 0)
                        <div class="rep-trend-bars">
                            @foreach($salesTrendMini as $st)
                                <div class="rep-trend-col" title="{{ $st['label'] }}: {{ $st['revenueFmt'] }} ({{ $st['orders'] }} {{ __('orders') }})">
                                    <div class="rep-trend-bar" style="height: {{ $st['pct'] }}%;"></div>
                                </div>
                            @endforeach
                        </div>
                        <div class="rep-trend-labels">
                            <span>{{ $salesTrendMini[0]['shortLabel'] ?? '' }}</span>
                            <span>{{ $salesTrendMini[count($salesTrendMini) - 1]['shortLabel'] ?? '' }}</span>
                        </div>
                    @else
                        <div class="text-xs text-[#858D87] py-4">{{ __('No completed sales trend data for this period.') }}</div>
                    @endif
                </div>

                @if($expenseCats->isNotEmpty())
                    <div class="pt-3 border-t border-[#E7EBE8]">
                        <h3 class="rep-mini-heading">{{ __('Expenses by Category') }}</h3>
                        <div class="rep-mini-list">
                            @foreach($expenseCats->take(5) as $cat)
                                <div class="rep-mini-row">
                                    <span class="text-[#858D87] truncate">{{ $cat->name }}</span>
                                    <span class="font-semibold text-[#252B27]">{{ $fmt((int) $cat->total) }}</span>
                                </div>
                            @endforeach
                        </div>
                    </div>
                @endif

                @if(count($branches) > 1)
                    <div class="pt-3 border-t border-[#E7EBE8]">
                        <h3 class="rep-mini-heading">{{ __('Revenue by Branch') }}</h3>
                        <div class="rep-mini-list">
                            @foreach($branches as $br)
                                <div class="rep-mini-row">
                                    <span class="text-[#858D87] truncate">{{ $br['branch'] }} ({{ $br['orders'] }})</span>
                                    <span class="font-semibold text-[#176B43]">{{ $fmt($br['revenue']) }}</span>
                                </div>
                            @endforeach
                        </div>
                    </div>
                @endif
            </div>
        </div>
    </section>

    {{-- G. RECENT TRANSACTIONS --}}
    <section class="rep-card" aria-label="{{ __('Recent Transactions') }}">
        <div class="rep-card-head">
            <div>
                <h2 class="rep-card-title">{{ __('Recent Transactions') }}</h2>
                <p class="rep-card-sub">{{ __('Searchable order and payment records for the selected period') }}</p>
            </div>

            <div class="rep-tx-filters no-print">
                <div class="rep-search-wrap">
                    <span class="rep-search-icon" aria-hidden="true">{!! icon_svg('search', 'h-4 w-4') !!}</span>
                    <input type="search" wire:model.live.debounce.300ms="txSearch"
                           class="rep-search-input"
                           placeholder="{{ __('Search #ID, cashier, customer...') }}"
                           aria-label="{{ __('Search transactions') }}">
                </div>

                <select wire:model.live="txMethod" class="rep-select rep-select--compact" aria-label="{{ __('Filter by payment method') }}">
                    <option value="all">{{ __('All Methods') }}</option>
                    <option value="cash">{{ __('Cash') }}</option>
                    <option value="khqr">KHQR</option>
                    <option value="aba">ABA</option>
                    <option value="card">{{ __('Card') }}</option>
                    <option value="credit">{{ __('Credit') }}</option>
                </select>

                <select wire:model.live="txStatus" class="rep-select rep-select--compact" aria-label="{{ __('Filter by status') }}">
                    <option value="all">{{ __('All Statuses') }}</option>
                    <option value="completed">{{ __('Completed') }}</option>
                    <option value="new">{{ __('New') }}</option>
                    <option value="preparing">{{ __('Preparing') }}</option>
                    <option value="ready">{{ __('Ready') }}</option>
                    <option value="cancelled">{{ __('Cancelled') }}</option>
                </select>

                @if($hasTxFilters)
                    <button type="button" wire:click="resetTransactionFilters" class="rep-btn-secondary">
                        {!! icon_svg('x', 'h-3.5 w-3.5') !!}
                        <span>{{ __('Clear') }}</span>
                    </button>
                @endif
            </div>
        </div>

        <div class="rep-table-wrap" wire:loading.class="opacity-50" wire:target="txSearch,txMethod,txStatus,txSort,txDir,period,from,to">
            @if($transactions->count() > 0)
                <table class="rep-table">
                    <thead>
                        <tr>
                            <th>
                                <button type="button" wire:click="sortTransactions('number')" class="rep-sort-btn">
                                    <span>{{ __('Transaction ID') }}</span>
                                    @if($txSort === 'number')
                                        <span class="text-[#278653]">{{ $txDir === 'asc' ? '↑' : '↓' }}</span>
                                    @endif
                                </button>
                            </th>
                            <th>
                                <button type="button" wire:click="sortTransactions('created_at')" class="rep-sort-btn">
                                    <span>{{ __('Date') }}</span>
                                    @if($txSort === 'created_at')
                                        <span class="text-[#278653]">{{ $txDir === 'asc' ? '↑' : '↓' }}</span>
                                    @endif
                                </button>
                            </th>
                            <th>{{ __('Cashier') }}</th>
                            <th>{{ __('Payment Method') }}</th>
                            <th style="text-align: right;">
                                <button type="button" wire:click="sortTransactions('total_minor')" class="rep-sort-btn" style="margin-left: auto;">
                                    <span>{{ __('Total Amount') }}</span>
                                    @if($txSort === 'total_minor')
                                        <span class="text-[#278653]">{{ $txDir === 'asc' ? '↑' : '↓' }}</span>
                                    @endif
                                </button>
                            </th>
                            <th style="text-align: right;">{{ __('Transaction Status') }}</th>
                        </tr>
                    </thead>
                    <tbody>
                        @foreach($transactions as $tx)
                            @php
                                $statusVal = $tx->status instanceof \BackedEnum ? $tx->status->value : (string) $tx->status;
                                $isCompleted = $statusVal === 'completed';
                                $verifiedPayment = $tx->payments->firstWhere('status', 'verified') ?? $tx->payments->first();
                                $payMethod = $verifiedPayment?->method
                                    ?? ($tx->payment_status === 'credit' ? 'credit' : null);
                                $payLabel = $payMethod ? ($methodLabels[$payMethod] ?? strtoupper($payMethod)) : __('Unpaid');
                                $txDate = $tx->completed_at ?? $tx->created_at;
                            @endphp
                            <tr wire:key="tx-{{ $tx->id }}">
                                <td>
                                    <a href="{{ route('app.orders.show', $tx) }}" wire:navigate class="rep-tx-id">
                                        {{ $tx->displayNumber() }}
                                    </a>
                                </td>
                                <td class="text-[#858D87]">
                                    {{ $txDate?->format('M j, Y · H:i') ?? '—' }}
                                </td>
                                <td>
                                    {{ $tx->placedBy?->name ?? __('POS Terminal') }}
                                </td>
                                <td class="text-[#858D87]">
                                    {{ $payLabel }}
                                </td>
                                <td style="text-align: right;" class="font-semibold {{ $isCompleted ? 'text-[#176B43]' : 'text-[#252B27]' }}">
                                    {{ $fmt((int) $tx->total_minor) }}
                                </td>
                                <td style="text-align: right;">
                                    <span class="rep-status {{ $isCompleted ? 'rep-status--green' : '' }}">
                                        <span class="rep-status-dot"></span>
                                        <span>{{ $statusLabels[$statusVal] ?? ucfirst($statusVal) }}</span>
                                    </span>
                                </td>
                            </tr>
                        @endforeach
                    </tbody>
                </table>
            @else
                <div class="rep-empty">
                    {!! icon_svg('receipt', 'h-8 w-8') !!}
                    <div>{{ $hasTxFilters ? __('No transactions match your current filters.') : __('No transactions recorded for this period.') }}</div>
                </div>
            @endif
        </div>

        @if($transactions->total() > 0)
            <div class="rep-pagination no-print">
                <span>
                    {{ __('Showing') }} {{ $transactions->firstItem() }}–{{ $transactions->lastItem() }} {{ __('of') }} {{ number_format($transactions->total()) }} {{ __('transactions') }}
                </span>

                @if($transactions->hasPages())
                    <div class="rep-page-btns">
                        <button type="button" wire:click="previousPage('txPage')" @disabled($transactions->onFirstPage()) class="rep-btn-secondary disabled:opacity-40 disabled:cursor-not-allowed">
                            {!! icon_svg('chevron-left', 'h-4 w-4') !!}
                            <span>{{ __('Previous') }}</span>
                        </button>
                        <button type="button" wire:click="nextPage('txPage')" @disabled(! $transactions->hasMorePages()) class="rep-btn-secondary disabled:opacity-40 disabled:cursor-not-allowed">
                            <span>{{ __('Next') }}</span>
                            {!! icon_svg('chevron-right', 'h-4 w-4') !!}
                        </button>
                    </div>
                @endif
            </div>
        @endif
    </section>
</div>
