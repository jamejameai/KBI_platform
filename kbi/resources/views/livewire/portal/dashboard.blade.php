<div>
    <x-page-header :title="__('Dashboard')" :subtitle="local_time(now(), 'l, j F Y')">
        <x-slot:actions>
            <div class="segmented" role="tablist" aria-label="{{ __('Period') }}">
                @foreach (['today' => __('Today'), 'last_7_days' => __('7 days'), 'this_month' => __('This month')] as $k => $label)
                    <button type="button" role="tab" wire:click="$set('period', '{{ $k }}')" aria-selected="{{ $period === $k ? 'true' : 'false' }}">{{ $label }}</button>
                @endforeach
            </div>
        </x-slot:actions>
    </x-page-header>

    @if ($checklist)
        <section class="card card-pad mb-6" aria-labelledby="start-title">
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

    <div wire:loading.class="opacity-60" wire:target="period" class="transition-opacity">
        <div class="grid grid-cols-2 lg:grid-cols-4 gap-3 sm:gap-4">
            <x-stat :label="__('Sales')" :value="money($s['revenue'])" :hint="trans_choice(':n completed order|:n completed orders', $s['orders'], ['n' => $s['orders']])" />
            <x-stat :label="__('Expenses')" :value="money($s['expenses'])" :href="$this->can('expenses.view') ? route('app.expenses') : null" />
            <x-stat :label="__('Gross profit (est.)')" :value="money($s['gross_profit'])" :tone="$s['gross_profit'] < 0 ? 'negative' : null"
                    :hint="__('Sales minus cost of goods')" />
            <x-stat :label="__('Net profit (est.)')" :value="money($s['net_profit'])" :tone="$s['net_profit'] < 0 ? 'negative' : ($s['net_profit'] > 0 ? 'positive' : null)"
                    :hint="__('After recorded expenses')" />
        </div>
        @if ($s['cost_data_incomplete'])
            <p class="mt-3 text-[13px] text-muted flex items-center gap-2"><span class="dot bg-caution"></span>{{ __('Some products sold have no cost price, so profit is overstated. Add cost prices in Products.') }}</p>
        @endif
    </div>

    <div class="mt-6 grid lg:grid-cols-3 gap-4">
        <section class="card card-pad lg:col-span-2" aria-labelledby="trend-title">
            <div class="flex items-baseline justify-between">
                <h2 id="trend-title" class="section-title">{{ __('Last 14 days') }}</h2>
                @if ($this->can('reports.view'))<a href="{{ route('app.reports') }}" wire:navigate class="text-sm font-medium text-muted hover:text-ink">{{ __('Reports') }} →</a>@endif
            </div>
            <x-chart-bars class="mt-5" :series="$series" :currency="$b->base_currency" />
        </section>

        <div class="space-y-4">
            <a href="{{ $this->can('debts.manage') ? route('app.debts') : '#' }}" wire:navigate class="card card-pad block hover:-translate-y-0.5 transition-transform">
                <p class="text-[13px] font-medium text-muted">{{ __('Customers owe you') }}</p>
                <p class="stat-value mt-1.5">{{ money($debts['outstanding']) }}</p>
                <p class="mt-1 text-[13px] text-muted">
                    {{ trans_choice(':n customer|:n customers', $debts['customers'], ['n' => $debts['customers']]) }}
                    @if ($debts['overdue'] > 0) · <span class="text-negative">{{ __(':amount overdue', ['amount' => money($debts['overdue'])]) }}</span>@endif
                </p>
            </a>
            <section class="card card-pad" aria-labelledby="low-title">
                <div class="flex items-baseline justify-between">
                    <h2 id="low-title" class="section-title">{{ __('Low stock') }}</h2>
                    @if ($this->can('inventory.view'))<a href="{{ route('app.inventory') }}" wire:navigate class="text-sm font-medium text-muted hover:text-ink">{{ __('Inventory') }} →</a>@endif
                </div>
                @forelse ($lowStock as $v)
                    <div class="flex items-center gap-3 py-2.5 {{ $loop->first ? 'mt-2' : 'border-t border-line' }}">
                        <span class="dot bg-caution shrink-0"></span>
                        <span class="text-[15px] truncate flex-1">{{ $v->label() }}</span>
                        <span class="text-[15px] font-semibold tabular-nums">{{ (int) $v->stock }}</span>
                    </div>
                @empty
                    <p class="mt-3 text-[15px] text-muted">{{ __('Everything is above its minimum level.') }}</p>
                @endforelse
            </section>
        </div>
    </div>

    <section class="card mt-4" aria-labelledby="recent-title">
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
                            <td class="text-right tabular-nums font-medium">{{ money($o->total_minor, $o->currency) }}</td>
                            <td class="hidden sm:table-cell text-right text-muted tabular-nums">{{ local_time($o->created_at, 'H:i') }}</td>
                        </tr>
                    @endforeach
                    </tbody>
                </table>
            </div>
        @endif
    </section>

    @if ($branches)
        <section class="card card-pad mt-4" aria-labelledby="branch-title">
            <h2 id="branch-title" class="section-title">{{ __('Branches') }}</h2>
            @php($maxB = max(1, collect($branches)->max('revenue')))
            <div class="mt-4 space-y-3">
                @foreach ($branches as $row)
                    <div>
                        <div class="flex justify-between text-[15px]"><span>{{ $row['branch'] }}</span><span class="tabular-nums font-medium">{{ money($row['revenue']) }}</span></div>
                        <div class="mt-1.5 h-2 rounded-full bg-mist overflow-hidden"><div class="h-full bg-ink rounded-full" style="width: {{ $row['revenue'] / $maxB * 100 }}%"></div></div>
                    </div>
                @endforeach
            </div>
        </section>
    @endif
</div>
