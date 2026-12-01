<?php

namespace App\Services;

use App\Models\Business;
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

    /** Equal-length period immediately preceding [$from, $to] for delta comparisons. */
    public static function previousPeriod(Carbon $from, Carbon $to): array
    {
        $days = (int) $from->copy()->startOfDay()->diffInDays($to->copy()->startOfDay()) + 1;
        $prevTo = $from->copy()->subDay()->endOfDay();
        $prevFrom = $prevTo->copy()->subDays(max(0, $days - 1))->startOfDay();

        return [$prevFrom, $prevTo];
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

    /** Revenue and expenses per day for charts. */
    public function dailySeries(Business $b, Carbon $from, Carbon $to, ?array $branchIds = null): array
    {
        $rev = $this->orders($b, $from, $to, $branchIds)
            ->selectRaw('DATE(completed_at) d, SUM(total_minor - tax_minor) v')->groupBy('d')->pluck('v', 'd');
        $exp = Expense::withoutGlobalScopes()->where('business_id', $b->id)->whereNull('voided_at')
            ->whereBetween('spent_on', [$from->toDateString(), $to->toDateString()])
            ->selectRaw('DATE(spent_on) d, SUM(base_amount_minor) v')->groupBy('d')->pluck('v', 'd');
        $out = [];
        for ($d = $from->copy()->startOfDay(); $d->lte($to); $d->addDay()) {
            $k = $d->toDateString();
            $out[] = ['date' => $k, 'revenue' => (int) ($rev[$k] ?? 0), 'expenses' => (int) ($exp[$k] ?? 0)];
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
        return Payment::withoutGlobalScopes()->where('business_id', $b->id)->where('status', 'verified')
            ->whereBetween('verified_at', [$from, $to])
            ->when($branchIds, fn ($q) => $q->whereHas('order', fn ($q) => $q->withoutGlobalScopes()->whereIn('branch_id', $branchIds)))
            ->groupBy('method')
            ->selectRaw('method, SUM(amount_minor) total, COUNT(*) c')->orderByDesc('total')->get()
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
