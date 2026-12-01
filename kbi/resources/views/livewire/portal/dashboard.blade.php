@php
    $primaryPeriods = [
        'today' => __('Daily'),
        'this_week' => __('Week'),
        'this_month' => __('Month'),
    ];
    $morePeriods = [
        'yesterday' => __('Yesterday'),
        'last_7_days' => __('Last 7 days'),
        'last_30_days' => __('Last 30 days'),
        'last_month' => __('Last month'),
        'last_90_days' => __('Last 90 days'),
        'this_year' => __('This year'),
        'custom' => __('Custom range'),
    ];
    $isMorePeriod = array_key_exists($effectivePeriod, $morePeriods);
    $channelTotal = max(1, array_sum(array_column($channels, 'revenue')));
    $methodTotal = max(1, array_sum(array_column($methods, 'total')));
    $deltaText = $revenueDelta !== null
        ? ($revenueDelta > 0 ? '+' : '').$revenueDelta.'% '.__('vs previous period')
        : null;
@endphp

<div>
    <x-page-header :title="__('Dashboard')" :subtitle="$periodLabel.' · '.$rangeLabel">
        <x-slot:actions>
            <div class="segmented" role="tablist" aria-label="{{ __('Period') }}">
                @foreach ($primaryPeriods as $k => $label)
                    <button type="button" role="tab" wire:click="setPeriod('{{ $k }}')" aria-selected="{{ $effectivePeriod === $k ? 'true' : 'false' }}">{{ $label }}</button>
                @endforeach
            </div>
            <select aria-label="{{ __('More reports') }}"
                    class="input !h-10 !w-auto !py-0 text-sm font-medium {{ $isMorePeriod ? 'ring-ink/30 text-ink' : 'text-muted' }}"
                    @change="if ($event.target.value) $wire.setPeriod($event.target.value)">
                <option value="" @selected(! $isMorePeriod)>{{ __('More') }}</option>
                @foreach ($morePeriods as $k => $label)
                    <option value="{{ $k }}" @selected($effectivePeriod === $k)>{{ $label }}</option>
                @endforeach
            </select>
        </x-slot:actions>
    </x-page-header>

    @if ($period === 'custom')
        <div class="mb-5 flex flex-wrap items-center gap-2.5 text-sm">
            <label class="inline-flex items-center gap-2 text-muted">
                <span>{{ __('From') }}</span>
                <input type="date" wire:model.live="from" class="input !h-9 w-auto text-sm">
            </label>
            <label class="inline-flex items-center gap-2 text-muted">
                <span>{{ __('To') }}</span>
                <input type="date" wire:model.live="to" class="input !h-9 w-auto text-sm">
            </label>
        </div>
    @endif

    @if ($checklist)
        <section class="card card-pad ring-1 ring-inset ring-black/[0.04] mb-6" aria-labelledby="start-title">
            <h2 id="start-title" class="section-title">{{ __('Getting started') }}</h2>
            <ul class="mt-3 grid sm:grid-cols-2 gap-2">
                @foreach ($checklist as $c)
                    <li><a href="{{ route($c['route']) }}" wire:navigate class="flex items-center gap-3 p-3 rounded-[var(--radius-md)] hover:bg-mist transition-colors">
                        <span class="h-5 w-5 rounded-full ring-1 ring-inset ring-gray shrink-0"></span>
                        <span class="text-[15px] font-medium">{{ $c['label'] }}</span>
                        {{ icon_svg('chevron-right', 'h-4 w-4 text-muted ml-auto') }}
                    </a></li>
                @endforeach
            </ul>
        </section>
    @endif

    <div wire:loading.class="opacity-60" wire:target="period,from,to,setPeriod" class="transition-opacity">
        {{-- Money KPIs: restrained typography, green reserved exclusively for money numbers --}}
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3 sm:gap-4">
            <x-stat
                :label="__('Sales')"
                :value="money($s['revenue'])"
                tone="positive"
                :meta="$deltaText"
                :hint="trans_choice(':n completed order|:n completed orders', $s['orders'], ['n' => $s['orders']]).($s['orders'] > 0 ? ' · '.__('avg :a', ['a' => money($s['avg_order'])]) : '')"
            />
            <x-stat
                :label="__('Expenses')"
                :value="money($s['expenses'])"
                tone="positive"
                :href="$this->can('expenses.view') ? route('app.expenses') : null"
                :hint="trans_choice(':n recorded expense|:n recorded expenses', $s['expense_count'], ['n' => $s['expense_count']])"
            />
            <x-stat
                :label="__('Gross profit (est.)')"
                :value="money($s['gross_profit'])"
                :tone="$s['gross_profit'] < 0 ? 'negative' : 'positive'"
                :hint="__('Sales minus :amount cost of goods', ['amount' => money($s['cogs'])])"
            />
            <x-stat
                :label="__('Net profit (est.)')"
                :value="money($s['net_profit'])"
                :tone="$s['net_profit'] < 0 ? 'negative' : 'positive'"
                :meta="$profitMargin !== null ? $profitMargin.'% '.__('margin') : null"
                :hint="__('After recorded expenses')"
            />
        </div>

        @if ($s['cost_data_incomplete'])
            <p class="mt-3 text-[13px] text-muted flex items-center gap-2"><span class="dot bg-caution shrink-0"></span>{{ __('Some products sold have no cost price, so profit is overstated. Add cost prices in Products.') }}</p>
        @endif

        {{-- Main analyst chart + clean money provenance side rail --}}
        <div class="mt-5 grid lg:grid-cols-3 gap-4 items-start">
            <x-chart-line
                class="lg:col-span-2"
                :chart="$chart"
                :currency="$b->base_currency"
                :delta="$revenueDelta"
                :period-expenses="$s['expenses']"
                :title="__('Revenue analytics')"
                :subtitle="$periodLabel.' · '.$rangeLabel"
                :link-href="$this->can('reports.view') ? route('app.reports', ['period' => $effectivePeriod]) : null"
                :link-label="__('Reports')"
            />

            <div class="space-y-4">
                {{-- Money sources: clean breakdown of where revenue & cash came from --}}
                <section class="card card-pad ring-1 ring-inset ring-black/[0.04]" aria-labelledby="sources-title">
                    <div class="flex items-baseline justify-between gap-2">
                        <h2 id="sources-title" class="section-title">{{ __('Money sources') }}</h2>
                        <span class="text-[12.5px] text-muted">{{ $periodLabel }}</span>
                    </div>

                    <div class="mt-4">
                        <p class="text-[12px] font-semibold uppercase tracking-[0.06em] text-muted">{{ __('Sales channels') }}</p>
                        @forelse ($channels as $ch)
                            <div class="mt-2.5">
                                <div class="flex items-baseline justify-between gap-2 text-[14px]">
                                    <span class="text-ink truncate">{{ __('order_channel.'.$ch['channel']) }} <span class="text-muted text-[12.5px]">· {{ $ch['orders'] }}</span></span>
                                    <span class="font-semibold tabular-nums text-positive shrink-0">{{ money($ch['revenue']) }}</span>
                                </div>
                                <div class="mt-1.5 h-1 rounded-full bg-mist overflow-hidden">
                                    <div class="h-full rounded-full bg-positive/55" style="width: {{ max(3, round($ch['revenue'] / $channelTotal * 100)) }}%"></div>
                                </div>
                            </div>
                        @empty
                            <p class="mt-2 text-[13.5px] text-muted">{{ __('No completed sales in this period.') }}</p>
                        @endforelse
                    </div>

                    <div class="mt-4 pt-4 border-t border-line">
                        <p class="text-[12px] font-semibold uppercase tracking-[0.06em] text-muted">{{ __('Payment methods') }}</p>
                        @forelse ($methods as $pm)
                            <div class="mt-2 flex items-baseline justify-between gap-2 text-[14px]">
                                <span class="text-ink truncate">{{ __(config('kbi.payment_methods.'.$pm['method'].'.label', $pm['method'])) }} <span class="text-muted text-[12.5px]">· {{ $pm['count'] }}</span></span>
                                <span class="font-semibold tabular-nums text-positive shrink-0">{{ money($pm['total']) }}</span>
                            </div>
                        @empty
                            <p class="mt-2 text-[13.5px] text-muted">{{ __('No verified payments in this period.') }}</p>
                        @endforelse
                    </div>

                    <div class="mt-4 pt-4 border-t border-line space-y-2 text-[14px]">
                        <div class="flex items-baseline justify-between gap-2">
                            <span class="text-muted">{{ __('Money in') }}</span>
                            <span class="font-semibold tabular-nums text-positive">{{ money($s['cash_in']) }}</span>
                        </div>
                        <div class="flex items-baseline justify-between gap-2">
                            <span class="text-muted">{{ __('Money out') }}</span>
                            <span class="font-semibold tabular-nums text-positive">{{ money($s['cash_out']) }}</span>
                        </div>
                        <div class="pt-2 border-t border-line flex items-baseline justify-between gap-2">
                            <a href="{{ $this->can('debts.manage') ? route('app.debts') : '#' }}" wire:navigate class="text-muted hover:text-ink transition-colors">
                                {{ __('Customers owe you') }}
                                <span class="block text-[12px]">
                                    {{ trans_choice(':n customer|:n customers', $debts['customers'], ['n' => $debts['customers']]) }}
                                    @if ($debts['overdue'] > 0) · {{ __(':amount overdue', ['amount' => money($debts['overdue'])]) }}@endif
                                </span>
                            </a>
                            <span class="font-bold tabular-nums text-positive shrink-0">{{ money($debts['outstanding']) }}</span>
                        </div>
                    </div>
                </section>

                <section class="card card-pad ring-1 ring-inset ring-black/[0.04]" aria-labelledby="low-title">
                    <div class="flex items-baseline justify-between">
                        <h2 id="low-title" class="section-title">{{ __('Low stock') }}</h2>
                        @if ($this->can('inventory.view'))<a href="{{ route('app.inventory') }}" wire:navigate class="text-sm font-medium text-muted hover:text-ink">{{ __('Inventory') }} →</a>@endif
                    </div>
                    @forelse ($lowStock as $v)
                        <div class="flex items-center gap-3 py-2.5 {{ $loop->first ? 'mt-2' : 'border-t border-line' }}">
                            <span class="dot bg-caution shrink-0"></span>
                            <span class="text-[14.5px] truncate flex-1">{{ $v->label() }}</span>
                            <span class="text-[14.5px] font-semibold tabular-nums">{{ (int) $v->stock }}</span>
                        </div>
                    @empty
                        <p class="mt-3 text-[14.5px] text-muted">{{ __('Everything is above its minimum level.') }}</p>
                    @endforelse
                </section>
            </div>
        </div>

        <section class="card ring-1 ring-inset ring-black/[0.04] mt-4" aria-labelledby="recent-title">
            <div class="flex items-center justify-between px-5 sm:px-6 pt-5">
                <h2 id="recent-title" class="section-title">{{ __('Recent orders') }}
                    @if ($openOrders)<span class="badge ml-2">{{ trans_choice(':n open|:n open', $openOrders, ['n' => $openOrders]) }}</span>@endif
                </h2>
                @if ($this->can('orders.view'))<a href="{{ route('app.orders') }}" wire:navigate class="text-sm font-medium text-muted hover:text-ink">{{ __('All orders') }} →</a>@endif
            </div>
            @if ($recent->isEmpty())
                <x-empty icon="receipt" :title="__('No orders yet')" :text="__('Orders from your point of sale, QR menu and online store appear here.')" />
            @else
                <div class="overflow-x-auto mt-2">
                    <table class="table">
                        <thead><tr><th>{{ __('Order') }}</th><th>{{ __('Source') }}</th><th>{{ __('Status') }}</th><th class="text-right">{{ __('Total') }}</th><th class="hidden sm:table-cell text-right">{{ __('Time') }}</th></tr></thead>
                        <tbody>
                        @foreach ($recent as $o)
                            <tr>
                                <td class="font-semibold tabular-nums"><a href="{{ route('app.orders.show', $o) }}" wire:navigate class="hover:underline underline-offset-4">{{ $o->displayNumber() }}</a></td>
                                <td class="text-muted">{{ __('order_channel.'.$o->channel) }}{{ $o->table ? ' · '.$o->table->name : '' }}</td>
                                <td><x-order-status :status="$o->status" /></td>
                                <td class="text-right tabular-nums font-semibold text-positive">{{ money($o->total_minor, $o->currency) }}</td>
                                <td class="hidden sm:table-cell text-right text-muted tabular-nums">{{ local_time($o->created_at, 'H:i') }}</td>
                            </tr>
                        @endforeach
                        </tbody>
                    </table>
                </div>
            @endif
        </section>

        @if ($branches)
            <section class="card card-pad ring-1 ring-inset ring-black/[0.04] mt-4" aria-labelledby="branch-title">
                <h2 id="branch-title" class="section-title">{{ __('Branches') }}</h2>
                @php($maxB = max(1, collect($branches)->max('revenue')))
                <div class="mt-4 space-y-3">
                    @foreach ($branches as $row)
                        <div>
                            <div class="flex justify-between text-[14.5px]">
                                <span>{{ $row['branch'] }} <span class="text-muted text-[13px]">· {{ $row['orders'] }}</span></span>
                                <span class="tabular-nums font-semibold text-positive">{{ money($row['revenue']) }}</span>
                            </div>
                            <div class="mt-1.5 h-1.5 rounded-full bg-mist overflow-hidden"><div class="h-full bg-positive/65 rounded-full" style="width: {{ max(2, $row['revenue'] / $maxB * 100) }}%"></div></div>
                        </div>
                    @endforeach
                </div>
            </section>
        @endif
    </div>
</div>
