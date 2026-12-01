{{--
  Smooth rounded SVG line analytics chart (monotone cubic spline, zero chart library).
  Supports hourly, daily, weekly, and monthly series with hover/touch/keyboard crosshair
  and an accessible data table for screen readers.
--}}
@props([
    'chart',
    'currency' => 'USD',
    'height' => 232,
    'title' => null,
    'subtitle' => null,
    'delta' => null,
    'periodExpenses' => null,
    'linkHref' => null,
    'linkLabel' => null,
])
@php
    $granularity = $chart['granularity'] ?? 'daily';
    $points = $chart['points'] ?? [];
    $count = count($points);
    $totalRevenue = array_sum(array_column($points, 'revenue'));
    $seriesExpenses = array_sum(array_column($points, 'expenses'));
    $displayExpenses = $periodExpenses !== null ? (int) $periodExpenses : $seriesExpenses;
    $totalOrders = array_sum(array_column($points, 'orders'));
    $hasData = $totalRevenue > 0 || $seriesExpenses > 0;
    $hasExpenses = $granularity !== 'hourly' && $seriesExpenses > 0;
    $avgRevenue = $count > 0 ? intdiv($totalRevenue, $count) : 0;

    $peakPoint = null;
    foreach ($points as $pt) {
        if ($peakPoint === null || $pt['revenue'] > $peakPoint['revenue']) {
            $peakPoint = $pt;
        }
    }

    $formatPointLabel = function (?array $pt) use ($granularity): string {
        if (! $pt) {
            return '—';
        }
        if ($granularity === 'hourly') {
            $h = (int) ($pt['hour'] ?? 0);

            return sprintf('%02d:00', $h);
        }
        if ($granularity === 'monthly') {
            return local_time($pt['date'], 'M Y');
        }
        if ($granularity === 'weekly' && ! empty($pt['end_date']) && $pt['end_date'] !== $pt['date']) {
            return local_time($pt['date'], 'j M').' – '.local_time($pt['end_date'], 'j M');
        }

        return local_time($pt['date'], 'D, j M');
    };

    $avgLabel = match ($granularity) {
        'hourly' => __('Hourly avg'),
        'weekly' => __('Weekly avg'),
        'monthly' => __('Monthly avg'),
        default => __('Daily avg'),
    };

    $granularityLabel = match ($granularity) {
        'hourly' => __('Hourly'),
        'weekly' => __('Weekly'),
        'monthly' => __('Monthly'),
        default => __('Daily'),
    };

    $hash = substr(md5($granularity.$currency.json_encode($points)), 0, 12);
    $gradId = 'pchart-grad-'.$hash;
    $payload = [
        'granularity' => $granularity,
        'currency' => $currency,
        'locale' => app()->getLocale(),
        'points' => $points,
        'labels' => [
            'order' => __('order'),
            'orders' => __('orders'),
            'expenses' => __('Expenses'),
        ],
    ];
@endphp

<section {{ $attributes->merge(['class' => 'card card-pad ring-1 ring-inset ring-black/[0.04]']) }}
         wire:key="pchart-{{ $hash }}"
         x-data="kbiPortalChart"
         data-chart="{{ json_encode($payload, JSON_UNESCAPED_UNICODE) }}">
    <div class="flex flex-wrap items-start justify-between gap-3">
        <div class="min-w-0">
            @if ($title)
                <h2 class="section-title">{{ $title }}</h2>
            @endif
            @if ($subtitle)
                <p class="mt-0.5 text-[13px] text-muted">{{ $subtitle }} · {{ $granularityLabel }}</p>
            @endif
        </div>
        <div class="flex flex-wrap items-center gap-3 text-[12.5px] text-muted shrink-0">
            <span class="inline-flex items-center gap-1.5 font-medium text-ink">
                <span class="h-2 w-2 rounded-full bg-positive"></span>{{ __('Revenue') }}
            </span>
            @if ($hasExpenses)
                <button type="button" @click="toggleExpenses()"
                        class="inline-flex items-center gap-1.5 cursor-pointer transition-opacity hover:text-ink"
                        :class="!showExpenses && 'opacity-45'"
                        :aria-pressed="showExpenses.toString()">
                    <span class="w-3.5 border-t-2 border-dashed border-gray"></span>{{ __('Expenses') }}
                </button>
            @endif
            @if ($linkHref && $linkLabel)
                <a href="{{ $linkHref }}" wire:navigate class="text-[13px] font-medium text-muted hover:text-ink transition-colors">{{ $linkLabel }} →</a>
            @endif
        </div>
    </div>

    <div class="mt-4 pt-3.5 border-t border-line grid grid-cols-2 sm:grid-cols-4 gap-3 sm:gap-4">
        <div>
            <p class="text-[12px] text-muted">{{ __('Period revenue') }}</p>
            <p class="mt-0.5 text-[17px] font-bold tabular-nums text-positive">{{ money($totalRevenue, $currency) }}</p>
            @if ($delta !== null)
                <p class="text-[11.5px] tabular-nums text-muted">{{ $delta > 0 ? '+' : '' }}{{ $delta }}% {{ __('vs previous period') }}</p>
            @endif
        </div>
        <div>
            <p class="text-[12px] text-muted">{{ __('Peak') }}</p>
            <p class="mt-0.5 text-[17px] font-bold tabular-nums text-positive">{{ $hasData && $peakPoint ? money($peakPoint['revenue'], $currency) : money(0, $currency) }}</p>
            <p class="text-[11.5px] text-muted truncate">{{ $hasData && $peakPoint && $peakPoint['revenue'] > 0 ? $formatPointLabel($peakPoint) : '—' }}</p>
        </div>
        <div>
            <p class="text-[12px] text-muted">{{ $avgLabel }}</p>
            <p class="mt-0.5 text-[17px] font-bold tabular-nums text-positive">{{ money($avgRevenue, $currency) }}</p>
            <p class="text-[11.5px] text-muted">{{ trans_choice(':n completed order|:n completed orders', $totalOrders, ['n' => $totalOrders]) }}</p>
        </div>
        <div>
            <p class="text-[12px] text-muted">{{ __('Expenses') }}</p>
            <p class="mt-0.5 text-[17px] font-bold tabular-nums text-positive">{{ money($displayExpenses, $currency) }}</p>
            <p class="text-[11.5px] text-muted">{{ $granularity === 'hourly' ? __('Recorded by day') : __('In this period') }}</p>
        </div>
    </div>

    <figure class="mt-5 w-full">
        @if (! $hasData)
            <div class="grid place-items-center text-[14.5px] text-muted rounded-[var(--radius-md)] bg-mist/70 px-4 text-center" style="height: {{ $height }}px">
                {{ __('No sales or expenses recorded in this period yet.') }}
            </div>
        @else
            <div class="pchart-box" x-ref="box" tabindex="0" style="height: {{ $height }}px"
                 aria-label="{{ $title ?? __('Revenue analytics') }}">
                <svg class="pchart-svg" x-ref="svg" aria-hidden="true">
                    <defs>
                        <linearGradient id="{{ $gradId }}" x1="0" y1="0" x2="0" y2="1">
                            <stop offset="0%" stop-color="#2f7d4f" stop-opacity="0.16" />
                            <stop offset="100%" stop-color="#2f7d4f" stop-opacity="0" />
                        </linearGradient>
                    </defs>
                    <g class="pchart-grid" x-ref="grid"></g>
                    <path x-ref="revArea" fill="url(#{{ $gradId }})" />
                    <path class="pchart-exp-line" x-ref="expLine" />
                    <path class="pchart-line" x-ref="revLine" />
                    <line class="pchart-guide" x-ref="guide" />
                    <circle class="pchart-exp-dot" x-ref="expDot" r="4" />
                    <circle class="pchart-dot" x-ref="dot" r="5" />
                </svg>
                <div class="pchart-tip" x-ref="tip" hidden>
                    <p class="pchart-tip-meta" x-ref="tipDate"></p>
                    <p class="pchart-tip-money mt-0.5" x-ref="tipRevenue"></p>
                    <p class="pchart-tip-meta mt-0.5" x-ref="tipOrders"></p>
                    <p class="pchart-tip-meta mt-0.5" x-ref="tipExpenseRow" hidden>{{ __('Expenses') }}: <span class="text-white font-medium" x-ref="tipExpense"></span></p>
                </div>
            </div>
        @endif

        <table class="sr-only">
            <caption>{{ $title ?? __('Revenue analytics') }}</caption>
            <thead><tr><th>{{ __('Period') }}</th><th>{{ __('Revenue') }}</th><th>{{ __('Expenses') }}</th><th>{{ __('Orders') }}</th></tr></thead>
            <tbody>
                @foreach ($points as $pt)
                    <tr>
                        <td>{{ $formatPointLabel($pt) }}</td>
                        <td>{{ money($pt['revenue'], $currency) }}</td>
                        <td>{{ money($pt['expenses'], $currency) }}</td>
                        <td>{{ $pt['orders'] }}</td>
                    </tr>
                @endforeach
            </tbody>
        </table>
    </figure>
</section>
