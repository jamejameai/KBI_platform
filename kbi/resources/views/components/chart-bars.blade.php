{{--
  Server-rendered SVG bar chart (no chart library). Revenue bars with an
  expense marker per day; an equivalent data table is provided for screen readers.
  $series: list of ['date' => 'Y-m-d', 'revenue' => int minor, 'expenses' => int minor]
--}}
@props(['series', 'currency' => 'USD', 'height' => 180])
@php
    $max = max(1, collect($series)->max(fn ($d) => max($d['revenue'], $d['expenses'])));
    $n = max(1, count($series));
    $w = 100 / $n;
    $hasData = collect($series)->contains(fn ($d) => $d['revenue'] > 0 || $d['expenses'] > 0);
    $labelEvery = $n > 16 ? (int) ceil($n / 8) : 1;
@endphp
<figure {{ $attributes->merge(['class' => 'w-full']) }}>
    @if (! $hasData)
        <div class="grid place-items-center text-[15px] text-muted rounded-[var(--radius-md)] bg-mist" style="height: {{ $height }}px">
            {{ __('No sales or expenses recorded in this period yet.') }}
        </div>
    @else
        <div class="relative" style="height: {{ $height }}px" aria-hidden="true">
            <svg viewBox="0 0 100 100" preserveAspectRatio="none" class="absolute inset-0 h-full w-full overflow-visible">
                @foreach ([25, 50, 75] as $g)
                    <line x1="0" x2="100" y1="{{ $g }}" y2="{{ $g }}" stroke="var(--color-line)" stroke-width="0.4" vector-effect="non-scaling-stroke" />
                @endforeach
                @foreach ($series as $i => $d)
                    @php($h = $d['revenue'] / $max * 100)
                    @php($e = $d['expenses'] / $max * 100)
                    <g class="origin-bottom [transform-box:fill-box] animate-[fade-up_var(--duration-slow)_var(--ease-out)_both]" style="animation-delay: {{ min($i * 18, 400) }}ms">
                        <rect x="{{ $i * $w + $w * 0.18 }}" y="{{ 100 - $h }}" width="{{ $w * 0.64 }}" height="{{ max($h, 0.6) }}" rx="0.8" fill="var(--color-ink)"
                              opacity="{{ $d['revenue'] > 0 ? 1 : 0.12 }}">
                            <title>{{ $d['date'] }} — {{ money($d['revenue'], $currency) }}</title>
                        </rect>
                        @if ($d['expenses'] > 0)
                            <rect x="{{ $i * $w + $w * 0.12 }}" y="{{ 100 - $e - 0.6 }}" width="{{ $w * 0.76 }}" height="1.2" fill="var(--color-caution)" />
                        @endif
                    </g>
                @endforeach
            </svg>
        </div>
        <div class="mt-2 flex text-[11px] text-muted tabular-nums" aria-hidden="true">
            @foreach ($series as $i => $d)
                <span class="text-center" style="width: {{ $w }}%">{{ $i % $labelEvery === 0 ? \Illuminate\Support\Carbon::parse($d['date'])->format('j') : '' }}</span>
            @endforeach
        </div>
        <figcaption class="mt-3 flex items-center gap-4 text-[13px] text-muted">
            <span class="inline-flex items-center gap-1.5"><span class="h-2.5 w-2.5 rounded-sm bg-ink"></span>{{ __('Revenue') }}</span>
            <span class="inline-flex items-center gap-1.5"><span class="h-0.5 w-3 bg-caution"></span>{{ __('Expenses') }}</span>
        </figcaption>
        <table class="sr-only">
            <caption>{{ __('Daily revenue and expenses') }}</caption>
            <thead><tr><th>{{ __('Date') }}</th><th>{{ __('Revenue') }}</th><th>{{ __('Expenses') }}</th></tr></thead>
            <tbody>
                @foreach ($series as $d)
                    <tr><td>{{ $d['date'] }}</td><td>{{ money($d['revenue'], $currency) }}</td><td>{{ money($d['expenses'], $currency) }}</td></tr>
                @endforeach
            </tbody>
        </table>
    @endif
</figure>
