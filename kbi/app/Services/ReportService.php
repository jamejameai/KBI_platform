<?php

namespace App\Services;

use App\Models\Business;
use App\Models\CashSession;
use App\Models\CustomerDebt;
use App\Models\Expense;
use App\Models\FinancialTransaction;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Payment;
use App\Models\ProductVariant;
use App\Models\Refund;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

/**
 * Financial figures derived only from recorded transactions.
 *
 * Definitions (all base currency, minor units):
 *   revenue      = Σ completed orders (total − tax) by completed_at
 *   refunds      = Σ refunds issued in period
 *   net_revenue  = revenue − refunds
 *   cogs         = Σ order cost snapshots − cost reversed by restocking refunds
 *   gross_profit = net_revenue − cogs
 *   expenses     = Σ non-voided expenses by spent_on
 *   net_profit   = gross_profit − expenses   (ESTIMATE — cash-basis, unaudited)
 * Debt collections are cash inflow, never revenue.
 */
class ReportService
{
    public static function period(string $key, ?string $from = null, ?string $to = null): array
    {
        $now = now();

        return match ($key) {
            'today' => [$now->copy()->startOfDay(), $now->copy()->endOfDay()],
            'yesterday' => [$now->copy()->subDay()->startOfDay(), $now->copy()->subDay()->endOfDay()],
            'this_week' => [$now->copy()->startOfWeek(Carbon::MONDAY), $now->copy()->endOfDay()],
            'last_7_days' => [$now->copy()->subDays(6)->startOfDay(), $now->copy()->endOfDay()],
            'last_30_days' => [$now->copy()->subDays(29)->startOfDay(), $now->copy()->endOfDay()],
            'last_90_days' => [$now->copy()->subDays(89)->startOfDay(), $now->copy()->endOfDay()],
            'this_month' => [$now->copy()->startOfMonth(), $now->copy()->endOfDay()],
            'last_month' => [$now->copy()->subMonthNoOverflow()->startOfMonth(), $now->copy()->subMonthNoOverflow()->endOfMonth()],
            'this_year' => [$now->copy()->startOfYear(), $now->copy()->endOfDay()],
            'custom' => [Carbon::parse($from ?? $now)->startOfDay(), Carbon::parse($to ?? $now)->endOfDay()],
            default => throw new \InvalidArgumentException('Unknown period'),
        };
    }

    /**
     * Equal-length or calendar-aligned previous period for delta comparisons.
     * Supports both previousPeriod(Carbon $from, Carbon $to) and previousPeriod(string $key, Carbon $from, Carbon $to).
     */
    public static function previousPeriod(Carbon|string $first, Carbon $second, ?Carbon $third = null): array
    {
        if ($first instanceof Carbon) {
            $from = $first;
            $to = $second;
            $days = (int) $from->copy()->startOfDay()->diffInDays($to->copy()->startOfDay()) + 1;
            $prevTo = $from->copy()->subDay()->endOfDay();
            $prevFrom = $prevTo->copy()->subDays(max(0, $days - 1))->startOfDay();

            return [$prevFrom, $prevTo];
        }

        $key = $first;
        $from = $second;
        $to = $third ?? $second;

        if ($key === 'today' || $key === 'yesterday') {
            return [$from->copy()->subDay()->startOfDay(), $from->copy()->subDay()->endOfDay()];
        }
        if ($key === 'this_week') {
            $daysElapsed = (int) $from->copy()->startOfDay()->diffInDays($to->copy()->startOfDay());
            $prevStart = $from->copy()->subWeek()->startOfDay();

            return [$prevStart, $prevStart->copy()->addDays($daysElapsed)->endOfDay()];
        }
        if ($key === 'this_month') {
            $prevStart = $from->copy()->subMonthNoOverflow()->startOfMonth();
            $daysElapsed = (int) $from->copy()->startOfDay()->diffInDays($to->copy()->startOfDay());

            return [$prevStart, $prevStart->copy()->addDays($daysElapsed)->endOfDay()];
        }
        if ($key === 'last_month') {
            $prev = $from->copy()->subMonthNoOverflow();

            return [$prev->copy()->startOfMonth(), $prev->copy()->endOfMonth()];
        }
        if ($key === 'this_year') {
            $prevStart = $from->copy()->subYearNoOverflow()->startOfYear();
            $daysElapsed = (int) $from->copy()->startOfDay()->diffInDays($to->copy()->startOfDay());

            return [$prevStart, $prevStart->copy()->addDays($daysElapsed)->endOfDay()];
        }
        $days = max(1, (int) $from->copy()->startOfDay()->diffInDays($to->copy()->startOfDay()) + 1);

        return [$from->copy()->subDays($days)->startOfDay(), $from->copy()->subDay()->endOfDay()];
    }

    private function orders(Business $b, Carbon $from, Carbon $to, ?array $branchIds)
    {
        // Columns are table-qualified because callers may join other tables (e.g. branches).
        return Order::withoutGlobalScopes()->where('orders.business_id', $b->id)->where('orders.status', 'completed')
            ->whereBetween('orders.completed_at', [$from, $to])
            ->when($branchIds, fn ($q) => $q->whereIn('orders.branch_id', $branchIds));
    }

    public function summary(Business $b, Carbon $from, Carbon $to, ?array $branchIds = null): array
    {
        $o = $this->orders($b, $from, $to, $branchIds);
        $agg = (clone $o)->selectRaw('COUNT(*) c, COALESCE(SUM(total_minor),0) t, COALESCE(SUM(tax_minor),0) tx, COALESCE(SUM(discount_minor),0) d, COALESCE(SUM(cost_total_minor),0) cost')->first();

        $refundQ = Refund::withoutGlobalScopes()->where('business_id', $b->id)->whereBetween('created_at', [$from, $to])
            ->when($branchIds, fn ($q) => $q->whereHas('order', fn ($q) => $q->withoutGlobalScopes()->whereIn('branch_id', $branchIds)));
        $refunds = (int) (clone $refundQ)->sum('amount_minor');
        $costReversed = (int) (clone $refundQ)->sum('cost_reversed_minor');

        $expAgg = Expense::withoutGlobalScopes()->where('business_id', $b->id)->whereNull('voided_at')
            ->whereBetween('spent_on', [$from->toDateString(), $to->toDateString()])
            ->when($branchIds, fn ($q) => $q->where(fn ($q) => $q->whereIn('branch_id', $branchIds)->orWhereNull('branch_id')))
            ->selectRaw('COUNT(*) c, COALESCE(SUM(base_amount_minor),0) s')
            ->first();
        $expenses = (int) $expAgg->s;
        $expenseCount = (int) $expAgg->c;

        $revenue = (int) $agg->t - (int) $agg->tx;
        $netRevenue = $revenue - $refunds;
        $cogs = (int) $agg->cost - $costReversed;
        $gross = $netRevenue - $cogs;

        $ledger = FinancialTransaction::withoutGlobalScopes()->where('business_id', $b->id)->whereBetween('occurred_at', [$from, $to])
            ->when($branchIds, fn ($q) => $q->where(fn ($q) => $q->whereIn('branch_id', $branchIds)->orWhereNull('branch_id')))
            ->selectRaw("COALESCE(SUM(CASE WHEN direction='in' THEN amount_minor ELSE 0 END),0) cin, COALESCE(SUM(CASE WHEN direction='out' THEN amount_minor ELSE 0 END),0) cout")
            ->first();

        // Profit is incomplete if tracked goods were sold with no recorded cost.
        $missingCost = OrderItem::withoutGlobalScopes()->where('business_id', $b->id)->whereNotNull('product_variant_id')
            ->where('unit_cost_minor', 0)->whereHas('order', fn ($q) => $q->withoutGlobalScopes()->where('status', 'completed')
            ->whereBetween('completed_at', [$from, $to]))->exists();

        return [
            'from' => $from, 'to' => $to,
            'orders' => (int) $agg->c,
            'gross_sales' => (int) $agg->t,
            'discounts' => (int) $agg->d,
            'tax' => (int) $agg->tx,
            'revenue' => $revenue,
            'refunds' => $refunds,
            'net_revenue' => $netRevenue,
            'cogs' => $cogs,
            'gross_profit' => $gross,
            'expenses' => $expenses,
            'expense_count' => $expenseCount,
            'net_profit' => $gross - $expenses,
            'avg_order' => $agg->c ? intdiv($revenue, (int) $agg->c) : 0,
            'cash_in' => (int) $ledger->cin,
            'cash_out' => (int) $ledger->cout,
            'net_cash' => (int) $ledger->cin - (int) $ledger->cout,
            'cost_data_incomplete' => $missingCost,
        ];
    }

    /**
     * Real cash flow statement for a period, reconciling opening balance, cash inflows,
     * outflows, drawer withdrawals, and closing balance from the ledger and cash sessions.
     */
    public function cashFlowReport(Business $b, Carbon $from, Carbon $to, ?array $branchIds = null): array
    {
        $priorLedger = FinancialTransaction::withoutGlobalScopes()
            ->where('business_id', $b->id)
            ->where('occurred_at', '<', $from)
            ->when($branchIds, fn ($q) => $q->where(fn ($q) => $q->whereIn('branch_id', $branchIds)->orWhereNull('branch_id')))
            ->selectRaw("COALESCE(SUM(CASE WHEN direction='in' THEN amount_minor ELSE -amount_minor END), 0) net")
            ->value('net');
        $priorLedgerNet = (int) ($priorLedger ?? 0);

        $periodSessions = CashSession::withoutGlobalScopes()
            ->where('business_id', $b->id)
            ->when($branchIds, fn ($q) => $q->whereIn('branch_id', $branchIds))
            ->where(function ($q) use ($from, $to) {
                $q->whereBetween('opened_at', [$from, $to])
                    ->orWhere(fn ($q) => $q->where('opened_at', '<', $from)->where(fn ($q) => $q->whereNull('closed_at')->orWhere('closed_at', '>=', $from)));
            })
            ->orderBy('opened_at')
            ->get();

        $earliestFloatByBranch = [];
        foreach ($periodSessions as $session) {
            if (! array_key_exists($session->branch_id, $earliestFloatByBranch)) {
                $earliestFloatByBranch[$session->branch_id] = (int) $session->opening_float_minor;
            }
        }
        $sessionOpeningFloat = array_sum($earliestFloatByBranch);

        $openingBalance = $priorLedgerNet !== 0 ? $priorLedgerNet : $sessionOpeningFloat;

        $ledger = FinancialTransaction::withoutGlobalScopes()
            ->where('business_id', $b->id)
            ->whereBetween('occurred_at', [$from, $to])
            ->when($branchIds, fn ($q) => $q->where(fn ($q) => $q->whereIn('branch_id', $branchIds)->orWhereNull('branch_id')))
            ->selectRaw("
                COALESCE(SUM(CASE WHEN direction='in' THEN amount_minor ELSE 0 END), 0) cin,
                COALESCE(SUM(CASE WHEN direction='out' THEN amount_minor ELSE 0 END), 0) cout
            ")
            ->first();

        $cashInflow = (int) ($ledger->cin ?? 0);
        $cashOutflow = (int) ($ledger->cout ?? 0);

        $cashWithdrawals = (int) Expense::withoutGlobalScopes()
            ->where('business_id', $b->id)
            ->whereNull('voided_at')
            ->where('paid_from_cash_drawer', true)
            ->whereBetween('spent_on', [$from->toDateString(), $to->toDateString()])
            ->when($branchIds, fn ($q) => $q->where(fn ($q) => $q->whereIn('branch_id', $branchIds)->orWhereNull('branch_id')))
            ->sum('base_amount_minor');

        $netCashFlow = $cashInflow - $cashOutflow;
        $closingBalance = $openingBalance + $netCashFlow;

        $totalFlow = $cashInflow + $cashOutflow;
        $inflowPct = $totalFlow > 0 ? round(($cashInflow / $totalFlow) * 100, 1) : 0.0;
        $outflowPct = $totalFlow > 0 ? round(($cashOutflow / $totalFlow) * 100, 1) : 0.0;

        return [
            'opening_balance' => $openingBalance,
            'cash_inflow' => $cashInflow,
            'cash_outflow' => $cashOutflow,
            'cash_withdrawals' => $cashWithdrawals,
            'net_cash_flow' => $netCashFlow,
            'closing_balance' => $closingBalance,
            'inflow_pct' => $inflowPct,
            'outflow_pct' => $outflowPct,
            'sessions_count' => $periodSessions->count(),
        ];
    }

    /** Revenue, expenses, orders, and profit per day for charts and sparklines. */
    public function dailySeries(Business $b, Carbon $from, Carbon $to, ?array $branchIds = null): array
    {
        $rev = $this->orders($b, $from, $to, $branchIds)
            ->selectRaw('DATE(completed_at) d, SUM(total_minor - tax_minor) v, SUM(cost_total_minor) cogs, COUNT(*) c')
            ->groupBy('d')
            ->get()
            ->keyBy('d');
        $exp = Expense::withoutGlobalScopes()->where('business_id', $b->id)->whereNull('voided_at')
            ->whereBetween('spent_on', [$from->toDateString(), $to->toDateString()])
            ->when($branchIds, fn ($q) => $q->where(fn ($q) => $q->whereIn('branch_id', $branchIds)->orWhereNull('branch_id')))
            ->selectRaw('DATE(spent_on) d, SUM(base_amount_minor) v')->groupBy('d')->pluck('v', 'd');
        $out = [];
        for ($d = $from->copy()->startOfDay(); $d->lte($to); $d->addDay()) {
            $k = $d->toDateString();
            $r = (int) ($rev[$k]->v ?? 0);
            $cogs = (int) ($rev[$k]->cogs ?? 0);
            $e = (int) ($exp[$k] ?? 0);
            $gross = $r - $cogs;
            $out[] = [
                'date' => $k,
                'label' => $d->format('M j'),
                'short_label' => $d->format('j'),
                'revenue' => $r,
                'expenses' => $e,
                'gross_profit' => $gross,
                'net_profit' => $gross - $e,
                'orders' => (int) ($rev[$k]->c ?? 0),
            ];
        }

        return $out;
    }

    /**
     * Adaptive revenue, expenses and order series for analyst line charts:
     * hourly for a single day, daily up to 45 days, weekly up to 180 days, monthly beyond.
     *
     * @return array{granularity: 'hourly'|'daily'|'weekly'|'monthly', points: list<array{key: string, date: string, end_date?: string, hour?: int, revenue: int, expenses: int, orders: int}>}
     */
    public function chartSeries(Business $b, Carbon $from, Carbon $to, ?array $branchIds = null): array
    {
        $daySpan = (int) $from->copy()->startOfDay()->diffInDays($to->copy()->startOfDay()) + 1;

        if ($daySpan <= 1) {
            $tz = (string) config('app.timezone', 'UTC');
            $buckets = [];
            for ($h = 0; $h < 24; $h++) {
                $buckets[$h] = ['revenue' => 0, 'orders' => 0];
            }
            $rows = $this->orders($b, $from, $to, $branchIds)->get(['orders.completed_at', 'orders.total_minor', 'orders.tax_minor']);
            foreach ($rows as $row) {
                $hour = (int) Carbon::parse($row->completed_at)->timezone($tz)->format('G');
                $buckets[$hour]['revenue'] += (int) $row->total_minor - (int) $row->tax_minor;
                $buckets[$hour]['orders']++;
            }
            $dateStr = $from->toDateString();
            $points = [];
            for ($h = 0; $h < 24; $h++) {
                $points[] = [
                    'key' => sprintf('%s %02d:00', $dateStr, $h),
                    'date' => $dateStr,
                    'hour' => $h,
                    'revenue' => $buckets[$h]['revenue'],
                    'expenses' => 0,
                    'orders' => $buckets[$h]['orders'],
                ];
            }

            return ['granularity' => 'hourly', 'points' => $points];
        }

        $revRows = $this->orders($b, $from, $to, $branchIds)
            ->selectRaw('DATE(orders.completed_at) d, COUNT(*) c, SUM(orders.total_minor - orders.tax_minor) v')
            ->groupBy('d')
            ->get()
            ->keyBy('d');

        $expRows = Expense::withoutGlobalScopes()->where('business_id', $b->id)->whereNull('voided_at')
            ->whereBetween('spent_on', [$from->toDateString(), $to->toDateString()])
            ->when($branchIds, fn ($q) => $q->where(fn ($q) => $q->whereIn('branch_id', $branchIds)->orWhereNull('branch_id')))
            ->selectRaw('DATE(spent_on) d, SUM(base_amount_minor) v')
            ->groupBy('d')
            ->pluck('v', 'd');

        if ($daySpan <= 45) {
            $points = [];
            for ($d = $from->copy()->startOfDay(); $d->lte($to); $d->addDay()) {
                $k = $d->toDateString();
                $r = $revRows->get($k);
                $points[] = [
                    'key' => $k,
                    'date' => $k,
                    'revenue' => (int) ($r->v ?? 0),
                    'expenses' => (int) ($expRows[$k] ?? 0),
                    'orders' => (int) ($r->c ?? 0),
                ];
            }

            return ['granularity' => 'daily', 'points' => $points];
        }

        if ($daySpan <= 180) {
            $weeks = [];
            for ($d = $from->copy()->startOfDay(); $d->lte($to); $d->addDay()) {
                $k = $d->toDateString();
                $weekStart = $d->copy()->startOfWeek(Carbon::MONDAY);
                if ($weekStart->lt($from->copy()->startOfDay())) {
                    $weekStart = $from->copy()->startOfDay();
                }
                $wk = $weekStart->toDateString();
                if (! isset($weeks[$wk])) {
                    $weeks[$wk] = [
                        'key' => $wk,
                        'date' => $wk,
                        'end_date' => $k,
                        'revenue' => 0,
                        'expenses' => 0,
                        'orders' => 0,
                    ];
                }
                $r = $revRows->get($k);
                $weeks[$wk]['end_date'] = $k;
                $weeks[$wk]['revenue'] += (int) ($r->v ?? 0);
                $weeks[$wk]['expenses'] += (int) ($expRows[$k] ?? 0);
                $weeks[$wk]['orders'] += (int) ($r->c ?? 0);
            }

            return ['granularity' => 'weekly', 'points' => array_values($weeks)];
        }

        $months = [];
        for ($m = $from->copy()->startOfMonth(); $m->lte($to); $m->addMonthNoOverflow()) {
            $mk = $m->format('Y-m');
            $months[$mk] = [
                'key' => $mk,
                'date' => $mk.'-01',
                'revenue' => 0,
                'expenses' => 0,
                'orders' => 0,
            ];
        }
        foreach ($revRows as $d => $r) {
            $mk = substr((string) $d, 0, 7);
            if (isset($months[$mk])) {
                $months[$mk]['revenue'] += (int) ($r->v ?? 0);
                $months[$mk]['orders'] += (int) ($r->c ?? 0);
            }
        }
        foreach ($expRows as $d => $v) {
            $mk = substr((string) $d, 0, 7);
            if (isset($months[$mk])) {
                $months[$mk]['expenses'] += (int) $v;
            }
        }

        return ['granularity' => 'monthly', 'points' => array_values($months)];
    }

    /** Completed sales grouped by order channel (POS, QR menu, online storefront, Telegram, etc.). */
    public function channelBreakdown(Business $b, Carbon $from, Carbon $to, ?array $branchIds = null): array
    {
        return $this->orders($b, $from, $to, $branchIds)
            ->groupBy('orders.channel')
            ->selectRaw('orders.channel, COUNT(*) c, SUM(orders.total_minor - orders.tax_minor) revenue')
            ->orderByDesc('revenue')
            ->get()
            ->map(fn ($r) => [
                'channel' => (string) $r->channel,
                'orders' => (int) $r->c,
                'revenue' => (int) $r->revenue,
            ])
            ->all();
    }

    /** Revenue and expenses grouped by daily, weekly, monthly, or yearly buckets. */
    public function trendSeries(Business $b, Carbon $from, Carbon $to, string $granularity = 'daily', ?array $branchIds = null): array
    {
        if ($granularity === 'yearly') {
            $endYear = (int) $to->year;
            $startYear = min((int) $from->year, $endYear - 3);
            $rangeFrom = Carbon::create($startYear, 1, 1, 0, 0, 0);
            $rangeTo = Carbon::create($endYear, 12, 31, 23, 59, 59);

            $revRows = $this->orders($b, $rangeFrom, $rangeTo, $branchIds)
                ->selectRaw('completed_at, (total_minor - tax_minor) rev, cost_total_minor cogs')
                ->get();
            $expRows = Expense::withoutGlobalScopes()
                ->where('business_id', $b->id)
                ->whereNull('voided_at')
                ->whereBetween('spent_on', [$rangeFrom->toDateString(), $rangeTo->toDateString()])
                ->when($branchIds, fn ($q) => $q->where(fn ($q) => $q->whereIn('branch_id', $branchIds)->orWhereNull('branch_id')))
                ->get(['spent_on', 'base_amount_minor']);

            $buckets = [];
            for ($y = $startYear; $y <= $endYear; $y++) {
                $yk = (string) $y;
                $buckets[$yk] = [
                    'date' => $yk,
                    'label' => $yk,
                    'short_label' => $yk,
                    'revenue' => 0,
                    'expenses' => 0,
                    'orders' => 0,
                ];
            }
            foreach ($revRows as $r) {
                $yk = (string) Carbon::parse($r->completed_at)->year;
                if (isset($buckets[$yk])) {
                    $buckets[$yk]['revenue'] += (int) $r->rev;
                    $buckets[$yk]['orders'] += 1;
                }
            }
            foreach ($expRows as $e) {
                $yk = (string) Carbon::parse($e->spent_on)->year;
                if (isset($buckets[$yk])) {
                    $buckets[$yk]['expenses'] += (int) $e->base_amount_minor;
                }
            }

            return array_values($buckets);
        }

        if ($granularity === 'weekly') {
            $start = $from->copy()->startOfWeek(Carbon::MONDAY);
            $end = $to->copy()->endOfWeek(Carbon::SUNDAY);
            if ($start->diffInWeeks($end) < 5) {
                $start = $to->copy()->subWeeks(7)->startOfWeek(Carbon::MONDAY);
            }
            $daily = $this->dailySeries($b, $start, $end, $branchIds);
            $buckets = [];
            foreach ($daily as $row) {
                $d = Carbon::parse($row['date']);
                $wk = $d->copy()->startOfWeek(Carbon::MONDAY)->toDateString();
                if (! isset($buckets[$wk])) {
                    $buckets[$wk] = [
                        'date' => $wk,
                        'label' => $d->copy()->startOfWeek(Carbon::MONDAY)->format('M j'),
                        'short_label' => $d->copy()->startOfWeek(Carbon::MONDAY)->format('M j'),
                        'revenue' => 0,
                        'expenses' => 0,
                        'orders' => 0,
                    ];
                }
                $buckets[$wk]['revenue'] += $row['revenue'];
                $buckets[$wk]['expenses'] += $row['expenses'];
                $buckets[$wk]['orders'] += $row['orders'];
            }

            return array_values($buckets);
        }

        if ($granularity === 'monthly') {
            $start = $from->copy()->startOfMonth();
            $end = $to->copy()->endOfMonth();
            if ($start->diffInMonths($end) < 5) {
                $start = $to->copy()->subMonthsNoOverflow(5)->startOfMonth();
            }
            $daily = $this->dailySeries($b, $start, $end, $branchIds);
            $buckets = [];
            foreach ($daily as $row) {
                $d = Carbon::parse($row['date']);
                $mk = $d->format('Y-m');
                if (! isset($buckets[$mk])) {
                    $buckets[$mk] = [
                        'date' => $mk,
                        'label' => $d->format('M Y'),
                        'short_label' => $d->format('M'),
                        'revenue' => 0,
                        'expenses' => 0,
                        'orders' => 0,
                    ];
                }
                $buckets[$mk]['revenue'] += $row['revenue'];
                $buckets[$mk]['expenses'] += $row['expenses'];
                $buckets[$mk]['orders'] += $row['orders'];
            }

            return array_values($buckets);
        }

        $effectiveFrom = $from->copy()->startOfDay();
        if ($effectiveFrom->diffInDays($to->copy()->startOfDay()) < 6) {
            $effectiveFrom = $to->copy()->subDays(13)->startOfDay();
        }

        return $this->dailySeries($b, $effectiveFrom, $to, $branchIds);
    }

    /** Sales grouped by product category for donut chart. */
    public function salesByCategory(Business $b, Carbon $from, Carbon $to, ?array $branchIds = null): array
    {
        $rows = OrderItem::withoutGlobalScopes()->where('order_items.business_id', $b->id)
            ->join('orders', 'orders.id', '=', 'order_items.order_id')
            ->leftJoin('products', 'products.id', '=', 'order_items.product_id')
            ->leftJoin('product_categories', 'product_categories.id', '=', 'products.product_category_id')
            ->where('orders.status', 'completed')
            ->whereBetween('orders.completed_at', [$from, $to])
            ->when($branchIds, fn ($q) => $q->whereIn('orders.branch_id', $branchIds))
            ->groupBy('products.product_category_id', 'product_categories.name_en', 'product_categories.name_km')
            ->selectRaw('products.product_category_id cat_id, product_categories.name_en, product_categories.name_km, SUM(order_items.line_total_minor) revenue, SUM(order_items.quantity) qty')
            ->orderByDesc('revenue')
            ->get();

        $total = max(1, (int) $rows->sum('revenue'));

        return $rows->map(function ($r) use ($total) {
            $name = app()->getLocale() === 'km' && $r->name_km
                ? $r->name_km
                : ($r->name_en ?: __('Uncategorized'));
            $rev = (int) $r->revenue;

            return [
                'name' => $name,
                'revenue' => $rev,
                'qty' => (int) $r->qty,
                'percent' => round($rev / $total * 100, 1),
            ];
        })->all();
    }

    /** Customer counts: total, newly created in period, and returning buyers. */
    public function customerOverview(Business $b, Carbon $from, Carbon $to, ?array $branchIds = null): array
    {
        $total = $b->customers()->count();
        $new = $b->customers()->whereBetween('created_at', [$from, $to])->count();

        $periodCustomerIds = $this->orders($b, $from, $to, $branchIds)
            ->whereNotNull('orders.customer_id')
            ->distinct()
            ->pluck('orders.customer_id');

        $returning = 0;
        if ($periodCustomerIds->isNotEmpty()) {
            $priorBuyers = Order::withoutGlobalScopes()
                ->where('business_id', $b->id)
                ->where('status', 'completed')
                ->whereIn('customer_id', $periodCustomerIds)
                ->where('completed_at', '<', $from)
                ->distinct()
                ->pluck('customer_id');

            $repeatInPeriod = $this->orders($b, $from, $to, $branchIds)
                ->whereIn('orders.customer_id', $periodCustomerIds)
                ->groupBy('orders.customer_id')
                ->havingRaw('COUNT(*) >= 2')
                ->pluck('orders.customer_id');

            $returning = $priorBuyers->merge($repeatInPeriod)->unique()->count();
        }

        return [
            'total' => $total,
            'new' => $new,
            'returning' => $returning,
            'active_in_period' => $periodCustomerIds->count(),
        ];
    }

    /** Daily new customer counts for KPI sparkline. */
    public function customerDailySeries(Business $b, Carbon $from, Carbon $to): array
    {
        $rows = $b->customers()
            ->whereBetween('created_at', [$from, $to])
            ->selectRaw('DATE(created_at) d, COUNT(*) c')
            ->groupBy('d')
            ->pluck('c', 'd');

        $out = [];
        for ($d = $from->copy()->startOfDay(); $d->lte($to); $d->addDay()) {
            $out[] = (int) ($rows[$d->toDateString()] ?? 0);
        }

        return $out;
    }

    /** Real-time inventory summary across active products and branches. */
    public function inventoryOverview(Business $b, ?array $branchIds = null): array
    {
        $totalProducts = $b->products()->whereNull('archived_at')->count();

        $variants = ProductVariant::withoutGlobalScopes()
            ->where('product_variants.business_id', $b->id)
            ->where('product_variants.is_active', true)
            ->join('products', 'products.id', '=', 'product_variants.product_id')
            ->whereNull('products.archived_at')
            ->where('products.track_stock', true)
            ->leftJoin('stock_levels', function ($join) use ($branchIds) {
                $join->on('stock_levels.product_variant_id', '=', 'product_variants.id');
                if ($branchIds) {
                    $join->whereIn('stock_levels.branch_id', $branchIds);
                }
            })
            ->groupBy('product_variants.id', 'product_variants.cost_minor', 'product_variants.low_stock_threshold')
            ->selectRaw('product_variants.id, product_variants.cost_minor, product_variants.low_stock_threshold, COALESCE(SUM(stock_levels.quantity), 0) qty')
            ->get();

        $availableStock = 0;
        $lowStock = 0;
        $outOfStock = 0;
        $inventoryValue = 0;

        foreach ($variants as $v) {
            $qty = (int) $v->qty;
            $threshold = (int) ($v->low_stock_threshold ?? 0);
            if ($qty > 0) {
                $availableStock += $qty;
                $inventoryValue += $qty * (int) ($v->cost_minor ?? 0);
            }
            if ($qty <= 0) {
                $outOfStock++;
            } elseif ($threshold > 0 && $qty <= $threshold) {
                $lowStock++;
            }
        }

        return [
            'total_products' => $totalProducts,
            'available_stock' => $availableStock,
            'low_stock' => $lowStock,
            'out_of_stock' => $outOfStock,
            'inventory_value' => $inventoryValue,
        ];
    }

    public function topProducts(Business $b, Carbon $from, Carbon $to, string $metric = 'revenue', int $limit = 5, ?array $branchIds = null): array
    {
        $order = match ($metric) {
            'quantity' => 'qty',
            'profit' => 'profit',
            default => 'revenue',
        };

        return OrderItem::withoutGlobalScopes()->where('order_items.business_id', $b->id)
            ->join('orders', 'orders.id', '=', 'order_items.order_id')
            ->where('orders.status', 'completed')->whereBetween('orders.completed_at', [$from, $to])
            ->when($branchIds, fn ($q) => $q->whereIn('orders.branch_id', $branchIds))
            ->whereNotNull('order_items.product_id')
            ->groupBy('order_items.product_id', 'order_items.name_en', 'order_items.name_km')
            ->selectRaw('order_items.product_id, order_items.name_en, order_items.name_km, SUM(order_items.quantity) qty,
                SUM(order_items.line_total_minor) revenue, SUM(order_items.line_total_minor - order_items.unit_cost_minor * order_items.quantity) profit')
            ->orderByDesc($order)->limit($limit)->get()
            ->map(fn ($r) => ['product_id' => $r->product_id, 'name' => app()->getLocale() === 'km' && $r->name_km ? $r->name_km : $r->name_en,
                'name_en' => $r->name_en, 'qty' => (int) $r->qty, 'revenue' => (int) $r->revenue, 'profit' => (int) $r->profit])->all();
    }

    public function paymentMethods(Business $b, Carbon $from, Carbon $to, ?array $branchIds = null): array
    {
        return Payment::withoutGlobalScopes()->where('payments.business_id', $b->id)->where('payments.status', 'verified')
            ->whereBetween('payments.verified_at', [$from, $to])
            ->when($branchIds, fn ($q) => $q->whereHas('order', fn ($q) => $q->withoutGlobalScopes()->whereIn('branch_id', $branchIds)))
            ->groupBy('payments.method')
            ->selectRaw('payments.method, SUM(payments.amount_minor) total, COUNT(*) c')->orderByDesc('total')->get()
            ->map(fn ($r) => ['method' => $r->method, 'total' => (int) $r->total, 'count' => (int) $r->c])->all();
    }

    public function branchBreakdown(Business $b, Carbon $from, Carbon $to): array
    {
        return $this->orders($b, $from, $to, null)->leftJoin('branches', 'branches.id', '=', 'orders.branch_id')
            ->groupBy('orders.branch_id', 'branches.name')
            ->selectRaw('orders.branch_id, branches.name, COUNT(*) c, SUM(orders.total_minor - orders.tax_minor) revenue')
            ->orderByDesc('revenue')->get()
            ->map(fn ($r) => ['branch' => $r->name ?? '—', 'orders' => (int) $r->c, 'revenue' => (int) $r->revenue])->all();
    }

    public function debtTotals(Business $b): array
    {
        $open = CustomerDebt::withoutGlobalScopes()->where('business_id', $b->id)->where('status', 'open');

        return [
            'outstanding' => (int) (clone $open)->sum(DB::raw('amount_minor - paid_minor')),
            'customers' => (int) (clone $open)->distinct()->count('customer_id'),
            'overdue' => (int) (clone $open)->whereNotNull('due_date')->where('due_date', '<', now()->toDateString())->sum(DB::raw('amount_minor - paid_minor')),
        ];
    }

    /** Simple demand forecast: average daily units over the last N days vs stock on hand. */
    public function restockSuggestions(Business $b, int $days = 14, int $coverDays = 7): array
    {
        $from = now()->subDays($days)->startOfDay();
        $sold = OrderItem::withoutGlobalScopes()->where('order_items.business_id', $b->id)
            ->join('orders', 'orders.id', '=', 'order_items.order_id')
            ->where('orders.status', 'completed')->where('orders.completed_at', '>=', $from)
            ->where('order_items.track_stock', true)->whereNotNull('order_items.product_variant_id')
            ->groupBy('order_items.product_variant_id')
            ->selectRaw('order_items.product_variant_id vid, SUM(order_items.quantity) qty')->pluck('qty', 'vid');
        if ($sold->isEmpty()) {
            return [];
        }
        $variants = ProductVariant::withoutGlobalScopes()->whereIn('id', $sold->keys())
            ->with(['product' => fn ($q) => $q->withoutGlobalScopes()])
            ->withSum(['stockLevels as stock' => fn ($q) => $q->withoutGlobalScopes()], 'quantity')->get();
        $out = [];
        foreach ($variants as $v) {
            $perDay = $sold[$v->id] / $days;
            $stock = (int) $v->stock;
            $daysLeft = $perDay > 0 ? $stock / $perDay : null;
            $suggest = max(0, (int) ceil($perDay * $coverDays) - $stock);
            if ($suggest > 0) {
                $out[] = ['name' => $v->label(), 'stock' => $stock, 'sold' => (int) $sold[$v->id], 'per_day' => round($perDay, 1),
                    'days_left' => $daysLeft !== null ? round($daysLeft, 1) : null, 'suggest' => $suggest];
            }
        }
        usort($out, fn ($a, $b) => ($a['days_left'] ?? 999) <=> ($b['days_left'] ?? 999));

        return $out;
    }
}
