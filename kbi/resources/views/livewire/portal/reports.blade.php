<div>
    <x-page-header :title="__('Reports')" :subtitle="local_time($fromDate, 'd M Y').' – '.local_time($toDate, 'd M Y')">
        <x-slot:actions>
            @if ($canExport)
                <a href="{{ route('app.reports.export', array_filter(['period' => $effectivePeriod, 'from' => $effectivePeriod === 'custom' ? $from : null, 'to' => $effectivePeriod === 'custom' ? $to : null])) }}" class="btn btn-secondary">{{ icon_svg('download', 'h-4 w-4') }} {{ __('Export CSV') }}</a>
            @endif
            <button type="button" onclick="window.print()" class="btn btn-secondary no-print">{{ icon_svg('printer', 'h-4 w-4') }} {{ __('Print') }}</button>
        </x-slot:actions>
    </x-page-header>

    <div class="flex flex-wrap gap-2 mb-5 no-print">
        <select wire:model.live="period" class="input !h-10 w-auto" aria-label="{{ __('Period') }}">
            @foreach (['today' => __('Today'), 'yesterday' => __('Yesterday'), 'this_week' => __('This week'), 'last_7_days' => __('Last 7 days'), 'last_30_days' => __('Last 30 days'), 'last_90_days' => __('Last 90 days'), 'this_month' => __('This month'), 'last_month' => __('Last month'), 'this_year' => __('This year'), 'custom' => __('Custom range')] as $k => $label)
                <option value="{{ $k }}">{{ $label }}</option>
            @endforeach
        </select>
        @if ($period === 'custom')
            <input type="date" wire:model.live="from" class="input !h-10 w-auto" aria-label="{{ __('From') }}">
            <input type="date" wire:model.live="to" class="input !h-10 w-auto" aria-label="{{ __('To') }}">
        @endif
    </div>

    <div wire:loading.class="opacity-60" class="transition-opacity space-y-4">
        <div class="grid grid-cols-2 lg:grid-cols-4 gap-3">
            <x-stat :label="__('Net revenue')" :value="money($s['net_revenue'])" tone="positive" :hint="__(':n orders · avg :a', ['n' => $s['orders'], 'a' => money($s['avg_order'])])" />
            <x-stat :label="__('Gross profit (est.)')" :value="money($s['gross_profit'])" :tone="$s['gross_profit'] < 0 ? 'negative' : 'positive'" />
            <x-stat :label="__('Expenses')" :value="money($s['expenses'])" tone="positive" />
            <x-stat :label="__('Net profit (est.)')" :value="money($s['net_profit'])" :tone="$s['net_profit'] < 0 ? 'negative' : 'positive'" />
        </div>

        <x-chart-line
            :chart="$chart"
            :currency="$b->base_currency"
            :height="224"
            :period-expenses="$s['expenses']"
            :title="__('Revenue and expenses')"
            :subtitle="local_time($fromDate, 'j M Y').' – '.local_time($toDate, 'j M Y')"
        />

        <div class="grid lg:grid-cols-2 gap-4 items-start">
            <section class="card card-pad">
                <h2 class="section-title">{{ __('Profit & loss') }}</h2>
                <dl class="mt-3 divide-hair text-[15px]">
                    @foreach ([[__('Gross sales (incl. tax)'), $s['gross_sales']], [__('Discounts given'), -$s['discounts']], [__('Tax collected'), -$s['tax']], [__('Revenue'), $s['revenue'], true],
                        [__('Refunds'), -$s['refunds']], [__('Net revenue'), $s['net_revenue'], true], [__('Cost of goods sold'), -$s['cogs']], [__('Gross profit (est.)'), $s['gross_profit'], true],
                        [__('Expenses'), -$s['expenses']], [__('Net profit (est.)'), $s['net_profit'], true]] as $row)
                        <div class="flex justify-between py-2.5 {{ ($row[2] ?? false) ? 'font-semibold' : '' }}"><dt>{{ $row[0] }}</dt><dd class="tabular-nums {{ $row[1] < 0 ? 'text-muted' : '' }}">{{ money($row[1]) }}</dd></div>
                    @endforeach
                </dl>
                <p class="hint">{{ __('Estimates from your recorded sales, product costs and expenses — not audited accounts. Discounts are already deducted from gross sales.') }}
                    @if ($s['cost_data_incomplete']) <strong>{{ __('Some sold products have no cost price, so profit is overstated.') }}</strong>@endif</p>
            </section>
            <section class="card card-pad">
                <h2 class="section-title">{{ __('Cash flow') }}</h2>
                <dl class="mt-3 divide-hair text-[15px]">
                    <div class="flex justify-between py-2.5"><dt>{{ __('Money in') }}</dt><dd class="tabular-nums text-positive">{{ money($s['cash_in']) }}</dd></div>
                    <div class="flex justify-between py-2.5"><dt>{{ __('Money out') }}</dt><dd class="tabular-nums">{{ money($s['cash_out']) }}</dd></div>
                    <div class="flex justify-between py-2.5 font-semibold"><dt>{{ __('Net cash flow') }}</dt><dd class="tabular-nums {{ $s['net_cash'] < 0 ? 'text-negative' : '' }}">{{ money($s['net_cash']) }}</dd></div>
                </dl>
                <p class="hint">{{ __('Includes payments received, debt collections, refunds, expenses and stock purchases paid.') }}</p>
                <h3 class="text-sm font-semibold mt-5">{{ __('Payment methods') }}</h3>
                @forelse ($methods as $m)
                    <div class="flex justify-between py-2 text-[15px] {{ $loop->first ? 'mt-1' : 'border-t border-line' }}"><span>{{ __(config('kbi.payment_methods.'.$m['method'].'.label')) }} <span class="text-muted">· {{ $m['count'] }}</span></span><span class="tabular-nums">{{ money($m['total']) }}</span></div>
                @empty
                    <p class="text-[15px] text-muted mt-2">{{ __('No verified payments in this period.') }}</p>
                @endforelse
                <div class="mt-4 rounded-[var(--radius-md)] bg-mist px-4 py-3 text-[15px] flex justify-between"><span>{{ __('Customers owe (now)') }}</span><span class="tabular-nums font-semibold">{{ money($debts['outstanding']) }}</span></div>
            </section>
        </div>

        <div class="grid lg:grid-cols-2 gap-4 items-start">
            <section class="card overflow-hidden">
                <div class="flex items-center justify-between px-5 pt-5">
                    <h2 class="section-title">{{ __('Top products') }}</h2>
                    <div class="segmented no-print" role="tablist">
                        @foreach (['revenue' => __('Sales'), 'quantity' => __('Qty'), 'profit' => __('Profit')] as $k => $label)
                            <button type="button" role="tab" wire:click="$set('rank', '{{ $k }}')" aria-selected="{{ $rank === $k ? 'true' : 'false' }}">{{ $label }}</button>
                        @endforeach
                    </div>
                </div>
                @if (! $top)
                    <p class="px-5 py-6 text-[15px] text-muted">{{ __('No product sales in this period.') }}</p>
                @else
                    <table class="table mt-2"><thead><tr><th>{{ __('Product') }}</th><th class="text-right">{{ __('Qty') }}</th><th class="text-right">{{ __('Sales') }}</th><th class="text-right">{{ __('Profit (est.)') }}</th></tr></thead>
                        <tbody>@foreach ($top as $p)<tr><td>{{ $p['name'] }}</td><td class="text-right tabular-nums">{{ $p['qty'] }}</td><td class="text-right tabular-nums">{{ money($p['revenue']) }}</td><td class="text-right tabular-nums">{{ money($p['profit']) }}</td></tr>@endforeach</tbody></table>
                @endif
            </section>
            <section class="card card-pad">
                <h2 class="section-title">{{ __('Expenses by category') }}</h2>
                @forelse ($expenseCats as $e)
                    <div class="flex justify-between py-2.5 text-[15px] {{ $loop->first ? 'mt-2' : 'border-t border-line' }}"><span>{{ $e->name_en ? (app()->getLocale() === 'km' && $e->name_km ? $e->name_km : $e->name_en) : __('Uncategorised') }}</span><span class="tabular-nums">{{ money((int) $e->total) }}</span></div>
                @empty
                    <p class="text-[15px] text-muted mt-2">{{ __('No expenses in this period.') }}</p>
                @endforelse
                @if ($branches)
                    <h3 class="text-sm font-semibold mt-6">{{ __('By branch') }}</h3>
                    @foreach ($branches as $br)
                        <div class="flex justify-between py-2 text-[15px] border-t border-line first-of-type:border-0"><span>{{ $br['branch'] }} <span class="text-muted">· {{ $br['orders'] }}</span></span><span class="tabular-nums">{{ money($br['revenue']) }}</span></div>
                    @endforeach
                @endif
            </section>
        </div>
    </div>
</div>
