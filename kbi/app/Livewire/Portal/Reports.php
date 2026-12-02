<?php

namespace App\Livewire\Portal;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Expense;
use App\Models\Order;
use App\Services\ReportService;
use App\Support\Money;
use Illuminate\Support\Carbon;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;
use Livewire\WithPagination;

#[Layout('components.layouts.portal')]
#[Title('Analytics & Reports')]
class Reports extends Component
{
    use InteractsWithBusiness;
    use WithPagination;

    protected string $permission = 'reports.view';

    #[Url]
    public string $period = 'this_month';

    #[Url]
    public string $from = '';

    #[Url]
    public string $to = '';

    #[Url]
    public string $granularity = 'daily';

    #[Url]
    public string $chartType = 'bar';

    #[Url]
    public string $rank = 'revenue';

    #[Url(except: '')]
    public string $txSearch = '';

    #[Url(except: 'all')]
    public string $txStatus = 'all';

    #[Url(except: 'all')]
    public string $txMethod = 'all';

    #[Url(except: 'created_at')]
    public string $txSort = 'created_at';

    #[Url(except: 'desc')]
    public string $txDir = 'desc';

    private const VALID_PERIODS = ['today', 'yesterday', 'this_week', 'this_month', 'last_month', 'this_year', 'custom'];

    private const VALID_GRANULARITIES = ['daily', 'weekly', 'monthly', 'yearly'];

    private const VALID_RANKS = ['revenue', 'quantity', 'profit'];

    private const VALID_SORTS = ['created_at', 'total_minor', 'number'];

    public function mount(): void
    {
        $this->authorizeTo('reports.view');

        if (! in_array($this->period, self::VALID_PERIODS, true)) {
            $this->period = 'this_month';
        }
        if (! in_array($this->granularity, self::VALID_GRANULARITIES, true)) {
            $this->granularity = 'daily';
        }
        if (! in_array($this->chartType, ['bar', 'line'], true)) {
            $this->chartType = 'bar';
        }
        if (! in_array($this->rank, self::VALID_RANKS, true)) {
            $this->rank = 'revenue';
        }
        if (! in_array($this->txSort, self::VALID_SORTS, true)) {
            $this->txSort = 'created_at';
        }
        if (! in_array($this->txDir, ['asc', 'desc'], true)) {
            $this->txDir = 'desc';
        }
        if ($this->from === '') {
            $this->from = now()->startOfMonth()->toDateString();
        }
        if ($this->to === '') {
            $this->to = now()->toDateString();
        }
    }

    public function updatedPeriod(): void
    {
        if (! in_array($this->period, self::VALID_PERIODS, true)) {
            $this->period = 'this_month';
        }
        if ($this->period === 'this_year' && $this->granularity === 'daily') {
            $this->granularity = 'monthly';
        } elseif (in_array($this->period, ['today', 'yesterday', 'this_week'], true) && $this->granularity === 'yearly') {
            $this->granularity = 'daily';
        }
        $this->resetPage('txPage');
    }

    public function updatedFrom(): void
    {
        $this->resetPage('txPage');
    }

    public function updatedTo(): void
    {
        $this->resetPage('txPage');
    }

    public function updatedTxSearch(): void
    {
        $this->resetPage('txPage');
    }

    public function updatedTxStatus(): void
    {
        $this->resetPage('txPage');
    }

    public function updatedTxMethod(): void
    {
        $this->resetPage('txPage');
    }

    public function setGranularity(string $granularity): void
    {
        if (in_array($granularity, self::VALID_GRANULARITIES, true)) {
            $this->granularity = $granularity;
        }
    }

    public function setChartType(string $type): void
    {
        if (in_array($type, ['bar', 'line'], true)) {
            $this->chartType = $type;
        }
    }

    public function setRank(string $rank): void
    {
        if (in_array($rank, self::VALID_RANKS, true)) {
            $this->rank = $rank;
        }
    }

    public function sortTransactions(string $column): void
    {
        if (! in_array($column, self::VALID_SORTS, true)) {
            return;
        }
        if ($this->txSort === $column) {
            $this->txDir = $this->txDir === 'desc' ? 'asc' : 'desc';
        } else {
            $this->txSort = $column;
            $this->txDir = 'desc';
        }
        $this->resetPage('txPage');
    }

    public function resetTransactionFilters(): void
    {
        $this->txSearch = '';
        $this->txStatus = 'all';
        $this->txMethod = 'all';
        $this->txSort = 'created_at';
        $this->txDir = 'desc';
        $this->resetPage('txPage');
    }

    private function resolvePeriod(): array
    {
        if ($this->period === 'custom') {
            try {
                $f = Carbon::parse($this->from ?: now()->startOfMonth()->toDateString())->startOfDay();
                $t = Carbon::parse($this->to ?: now()->toDateString())->endOfDay();
                if ($f->gt($t)) {
                    [$f, $t] = [$t->copy()->startOfDay(), $f->copy()->endOfDay()];
                }
                if ($f->diffInDays($t) > 731) {
                    $f = $t->copy()->subDays(730)->startOfDay();
                }

                return [$f, $t];
            } catch (\Throwable) {
                return ReportService::period('this_month');
            }
        }

        return ReportService::period($this->period);
    }

    /**
     * Computes percentage change vs previous period.
     *
     * @return array{available: bool, percent: float, direction: string, label: string}
     */
    private function delta(int $current, int $previous): array
    {
        if ($previous === 0) {
            if ($current === 0) {
                return ['available' => false, 'percent' => 0.0, 'direction' => 'flat', 'label' => '0.0%'];
            }

            return [
                'available' => true,
                'percent' => 100.0,
                'direction' => $current > 0 ? 'up' : 'down',
                'label' => $current > 0 ? '+100%' : '-100%',
            ];
        }

        $pct = round((($current - $previous) / abs($previous)) * 100, 1);
        $dir = $pct > 0 ? 'up' : ($pct < 0 ? 'down' : 'flat');
        $sign = $pct > 0 ? '+' : '';

        return [
            'available' => true,
            'percent' => $pct,
            'direction' => $dir,
            'label' => $sign.number_format($pct, 1).'%',
        ];
    }

    private function niceMax(float $rawMax): float
    {
        if ($rawMax <= 0) {
            return 100.0;
        }
        $exp = floor(log10($rawMax));
        $base = pow(10, $exp);
        $frac = $rawMax / $base;
        $nice = match (true) {
            $frac <= 1 => 1.0,
            $frac <= 2 => 2.0,
            $frac <= 2.5 => 2.5,
            $frac <= 5 => 5.0,
            default => 10.0,
        };

        return $nice * $base;
    }

    private function formatAxisTick(float $value, string $currency): string
    {
        $val = $currency === 'KHR' ? $value : $value / 100;
        $sym = $currency === 'KHR' ? '៛' : '$';
        $abs = abs($val);
        if ($abs >= 1_000_000) {
            $num = rtrim(rtrim(number_format($val / 1_000_000, 1, '.', ''), '0'), '.').'M';
        } elseif ($abs >= 1_000) {
            $num = rtrim(rtrim(number_format($val / 1_000, 1, '.', ''), '0'), '.').'k';
        } elseif ($currency === 'KHR') {
            $num = (string) round($val);
        } else {
            $num = floor($val) == $val ? (string) (int) $val : number_format($val, 2, '.', '');
        }

        return $currency === 'KHR' ? $num.$sym : $sym.$num;
    }

    /** @param list<array{x:float,y:float}> $points */
    private function smoothLinePath(array $points): string
    {
        $n = count($points);
        if ($n === 0) {
            return '';
        }
        if ($n === 1) {
            return sprintf('M %.2f %.2f', $points[0]['x'], $points[0]['y']);
        }
        $d = sprintf('M %.2f %.2f', $points[0]['x'], $points[0]['y']);
        for ($i = 0; $i < $n - 1; $i++) {
            $p0 = $points[max(0, $i - 1)];
            $p1 = $points[$i];
            $p2 = $points[$i + 1];
            $p3 = $points[min($n - 1, $i + 2)];
            $cp1x = $p1['x'] + ($p2['x'] - $p0['x']) / 6;
            $cp1y = $p1['y'] + ($p2['y'] - $p0['y']) / 6;
            $cp2x = $p2['x'] - ($p3['x'] - $p1['x']) / 6;
            $cp2y = $p2['y'] - ($p3['y'] - $p1['y']) / 6;
            $d .= sprintf(' C %.2f %.2f, %.2f %.2f, %.2f %.2f', $cp1x, $cp1y, $cp2x, $cp2y, $p2['x'], $p2['y']);
        }

        return $d;
    }

    /** @param list<array{x:float,y:float}> $points */
    private function smoothAreaPath(array $points, float $baselineY): string
    {
        if (empty($points)) {
            return '';
        }
        $last = $points[count($points) - 1];
        $first = $points[0];

        return $this->smoothLinePath($points).sprintf(' L %.2f %.2f L %.2f %.2f Z', $last['x'], $baselineY, $first['x'], $baselineY);
    }

    /**
     * Server-side SVG geometry for Revenue & Expenses Analytics (supports both Grouped Bar and Line charts).
     */
    private function buildRevenueExpenseChart(array $series, string $currency): array
    {
        $vw = 760.0;
        $vh = 286.0;
        $pad = ['top' => 18.0, 'right' => 18.0, 'bottom' => 34.0, 'left' => 62.0];
        $plotW = $vw - $pad['left'] - $pad['right'];
        $plotH = $vh - $pad['top'] - $pad['bottom'];
        $baselineY = $pad['top'] + $plotH;

        $n = count($series);
        $rawMax = 0.0;
        $hasData = false;
        foreach ($series as $row) {
            $rev = max(0, (int) ($row['revenue'] ?? 0));
            $exp = max(0, (int) ($row['expenses'] ?? 0));
            if ($rev > 0 || $exp > 0) {
                $hasData = true;
            }
            $rawMax = max($rawMax, (float) $rev, (float) $exp);
        }

        $maxVal = $this->niceMax($rawMax * 1.12);
        $yTicks = [];
        for ($i = 0; $i <= 4; $i++) {
            $v = ($maxVal / 4) * (4 - $i);
            $y = $pad['top'] + ($plotH / 4) * $i;
            $yTicks[] = [
                'y' => round($y, 2),
                'label' => $this->formatAxisTick($v, $currency),
            ];
        }

        $maxLabels = 8;
        $step = $n > $maxLabels ? (int) ceil($n / $maxLabels) : 1;
        $slotW = $n > 0 ? $plotW / $n : $plotW;
        $barGap = min(4.0, max(2.0, $slotW * 0.06));
        $groupW = min(44.0, max(8.0, $slotW * 0.62));
        $barW = max(3.5, ($groupW - $barGap) / 2);

        $points = [];
        $revCoords = [];
        $expCoords = [];

        foreach ($series as $i => $row) {
            $rev = max(0, (int) ($row['revenue'] ?? 0));
            $exp = max(0, (int) ($row['expenses'] ?? 0));
            $orders = (int) ($row['orders'] ?? 0);

            $centerX = $n === 1
                ? $pad['left'] + $plotW / 2
                : $pad['left'] + $slotW * ($i + 0.5);

            $lineX = $n <= 1
                ? $pad['left'] + $plotW / 2
                : $pad['left'] + ($i / ($n - 1)) * $plotW;

            $revY = $baselineY - ($rev / $maxVal) * $plotH;
            $expY = $baselineY - ($exp / $maxVal) * $plotH;

            $revH = max($rev > 0 ? 3.0 : 0.0, $baselineY - $revY);
            $expH = max($exp > 0 ? 3.0 : 0.0, $baselineY - $expY);

            $revCoords[] = ['x' => round($lineX, 2), 'y' => round($revY, 2)];
            $expCoords[] = ['x' => round($lineX, 2), 'y' => round($expY, 2)];

            $showX = ($i % $step === 0) || ($i === $n - 1 && ($n - 1) % $step >= max(1, (int) floor($step / 2)));

            $points[] = [
                'index' => $i,
                'label' => (string) ($row['label'] ?? $row['date'] ?? ''),
                'shortLabel' => (string) ($row['short_label'] ?? $row['label'] ?? ''),
                'showX' => $showX,
                'cx' => round($centerX, 2),
                'lx' => round($lineX, 2),
                'revY' => round($revY, 2),
                'expY' => round($expY, 2),
                'revBarX' => round($centerX - $barW - $barGap / 2, 2),
                'revBarY' => round($baselineY - $revH, 2),
                'revBarH' => round($revH, 2),
                'expBarX' => round($centerX + $barGap / 2, 2),
                'expBarY' => round($baselineY - $expH, 2),
                'expBarH' => round($expH, 2),
                'barW' => round($barW, 2),
                'hitX' => round($pad['left'] + $slotW * $i, 2),
                'hitW' => round($slotW, 2),
                'pctBar' => round(($centerX / $vw) * 100, 2),
                'pctLine' => round(($lineX / $vw) * 100, 2),
                'revenue' => $rev,
                'expenses' => $exp,
                'net' => $rev - $exp,
                'orders' => $orders,
                'revenueFmt' => Money::format($rev, $currency),
                'expensesFmt' => Money::format($exp, $currency),
                'netFmt' => Money::format($rev - $exp, $currency),
            ];
        }

        return [
            'vw' => $vw,
            'vh' => $vh,
            'pad' => $pad,
            'baselineY' => round($baselineY, 2),
            'hasData' => $hasData,
            'yTicks' => $yTicks,
            'points' => $points,
            'revLinePath' => $this->smoothLinePath($revCoords),
            'revAreaPath' => $this->smoothAreaPath($revCoords, $baselineY),
            'expLinePath' => $this->smoothLinePath($expCoords),
        ];
    }

    /** Compact sales trend bar strip for the Sales Performance section. */
    private function buildSalesTrendMini(array $series, string $currency): array
    {
        $max = 0;
        foreach ($series as $row) {
            $max = max($max, (int) ($row['revenue'] ?? 0));
        }

        $items = [];
        $slice = count($series) > 14 ? array_slice($series, -14) : $series;
        foreach ($slice as $row) {
            $rev = max(0, (int) ($row['revenue'] ?? 0));
            $pct = $max > 0 ? max($rev > 0 ? 6 : 0, (int) round(($rev / $max) * 100)) : 0;
            $items[] = [
                'label' => (string) ($row['label'] ?? ''),
                'shortLabel' => (string) ($row['short_label'] ?? ''),
                'revenue' => $rev,
                'revenueFmt' => Money::format($rev, $currency),
                'orders' => (int) ($row['orders'] ?? 0),
                'pct' => $pct,
            ];
        }

        return $items;
    }

    public function render(ReportService $reports)
    {
        $b = $this->business();
        $currency = $b->base_currency;
        [$from, $to] = $this->resolvePeriod();
        [$prevFrom, $prevTo] = ReportService::previousPeriod($this->period, $from, $to);
        $branchIds = $this->branchIds();

        $summary = $reports->summary($b, $from, $to, $branchIds);
        $prevSummary = $reports->summary($b, $prevFrom, $prevTo, $branchIds);

        $deltas = [
            'net_revenue' => $this->delta($summary['net_revenue'], $prevSummary['net_revenue']),
            'gross_profit' => $this->delta($summary['gross_profit'], $prevSummary['gross_profit']),
            'expenses' => $this->delta($summary['expenses'], $prevSummary['expenses']),
            'orders' => $this->delta($summary['orders'], $prevSummary['orders']),
        ];

        $grossMargin = $summary['net_revenue'] > 0
            ? round(($summary['gross_profit'] / $summary['net_revenue']) * 100, 1)
            : 0.0;
        $netMargin = $summary['net_revenue'] > 0
            ? round(($summary['net_profit'] / $summary['net_revenue']) * 100, 1)
            : 0.0;

        $trendSeries = $reports->trendSeries($b, $from, $to, $this->granularity, $branchIds);
        $chart = $this->buildRevenueExpenseChart($trendSeries, $currency);
        $salesTrendMini = $this->buildSalesTrendMini($trendSeries, $currency);

        $cashFlow = $reports->cashFlowReport($b, $from, $to, $branchIds);

        $topProductsRaw = $reports->topProducts($b, $from, $to, $this->rank, 8, $branchIds);
        $metricKey = match ($this->rank) {
            'quantity' => 'qty',
            'profit' => 'profit',
            default => 'revenue',
        };
        $topMax = 0;
        foreach ($topProductsRaw as $row) {
            $topMax = max($topMax, max(0, (int) ($row[$metricKey] ?? 0)));
        }
        $topProducts = array_map(function (array $row) use ($metricKey, $topMax) {
            $val = max(0, (int) ($row[$metricKey] ?? 0));
            $row['bar_pct'] = $topMax > 0 ? max($val > 0 ? 4 : 0, (int) round(($val / $topMax) * 100)) : 0;

            return $row;
        }, $topProductsRaw);

        $expenseCats = Expense::withoutGlobalScopes()
            ->where('expenses.business_id', $b->id)
            ->whereNull('expenses.voided_at')
            ->whereBetween('expenses.spent_on', [$from->toDateString(), $to->toDateString()])
            ->when($branchIds, fn ($q) => $q->where(fn ($q) => $q->whereIn('expenses.branch_id', $branchIds)->orWhereNull('expenses.branch_id')))
            ->leftJoin('expense_categories', 'expense_categories.id', '=', 'expenses.expense_category_id')
            ->groupBy('expense_categories.name_en', 'expense_categories.name_km')
            ->selectRaw('expense_categories.name_en, expense_categories.name_km, SUM(expenses.base_amount_minor) as total, COUNT(*) as entries')
            ->orderByDesc('total')
            ->get()
            ->map(function ($cat) {
                $cat->name = app()->getLocale() === 'km' && $cat->name_km
                    ? $cat->name_km
                    : ($cat->name_en ?: __('Uncategorized'));

                return $cat;
            });

        $methods = $reports->paymentMethods($b, $from, $to, $branchIds);
        $branches = $branchIds === null ? $reports->branchBreakdown($b, $from, $to) : [];
        $debts = $reports->debtTotals($b);

        // Paginated, searchable, filterable, sortable Recent Transactions
        $txQuery = Order::withoutGlobalScopes()
            ->where('orders.business_id', $b->id)
            ->where(function ($q) use ($from, $to) {
                $q->whereBetween('orders.completed_at', [$from, $to])
                    ->orWhere(fn ($q2) => $q2->whereNull('orders.completed_at')->whereBetween('orders.created_at', [$from, $to]));
            })
            ->when($branchIds, fn ($q) => $q->whereIn('orders.branch_id', $branchIds))
            ->with(['placedBy:id,name', 'customer:id,name', 'payments:id,order_id,method,status,amount_minor']);

        if ($this->txStatus !== 'all') {
            $txQuery->where('orders.status', $this->txStatus);
        }

        if ($this->txMethod !== 'all') {
            if ($this->txMethod === 'credit') {
                $txQuery->where('orders.payment_status', 'credit');
            } else {
                $txQuery->whereHas('payments', fn ($q) => $q->withoutGlobalScopes()->where('method', $this->txMethod));
            }
        }

        $search = trim($this->txSearch);
        if ($search !== '') {
            $numeric = ltrim($search, '#0');
            $txQuery->where(function ($q) use ($search, $numeric) {
                if ($numeric !== '' && ctype_digit($numeric)) {
                    $q->where('orders.number', (int) $numeric)
                        ->orWhereRaw('CAST(orders.number AS TEXT) LIKE ?', ['%'.$numeric.'%']);
                }
                $q->orWhere('orders.customer_name', 'like', '%'.$search.'%')
                    ->orWhereHas('placedBy', fn ($u) => $u->where('name', 'like', '%'.$search.'%'))
                    ->orWhereHas('customer', fn ($c) => $c->where('name', 'like', '%'.$search.'%'));
            });
        }

        $sortCol = match ($this->txSort) {
            'total_minor' => 'orders.total_minor',
            'number' => 'orders.number',
            default => 'orders.created_at',
        };
        $transactions = $txQuery
            ->orderBy($sortCol, $this->txDir)
            ->orderByDesc('orders.id')
            ->paginate(10, ['*'], 'txPage');

        $periodLabels = [
            'today' => __('Today'),
            'yesterday' => __('Yesterday'),
            'this_week' => __('This Week'),
            'this_month' => __('This Month'),
            'last_month' => __('Last Month'),
            'this_year' => __('This Year'),
            'custom' => __('Custom Range'),
        ];

        $prevRangeLabel = $prevFrom->isSameDay($prevTo)
            ? $prevFrom->format('M j, Y')
            : $prevFrom->format('M j').' – '.$prevTo->format('M j, Y');

        $activeRangeLabel = $from->isSameDay($to)
            ? $from->format('M j, Y')
            : $from->format('M j, Y').' – '.$to->format('M j, Y');

        return view('livewire.portal.reports', [
            'business' => $b,
            'currency' => $currency,
            'summary' => $summary,
            'prevSummary' => $prevSummary,
            'deltas' => $deltas,
            'grossMargin' => $grossMargin,
            'netMargin' => $netMargin,
            'chart' => $chart,
            'salesTrendMini' => $salesTrendMini,
            'cashFlow' => $cashFlow,
            'topProducts' => $topProducts,
            'methods' => $methods,
            'branches' => $branches,
            'debts' => $debts,
            'expenseCats' => $expenseCats,
            'transactions' => $transactions,
            'periodLabels' => $periodLabels,
            'activeRangeLabel' => $activeRangeLabel,
            'prevRangeLabel' => $prevRangeLabel,
            'canExport' => $this->can('reports.export'),
            'fromDate' => $from,
            'toDate' => $to,
        ]);
    }
}
