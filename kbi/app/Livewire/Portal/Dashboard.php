<?php

namespace App\Livewire\Portal;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Order;
use App\Models\Product;
use App\Services\InventoryService;
use App\Services\ReportService;
use App\Support\Money;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Storage;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;

#[Layout('components.layouts.portal')]
#[Title('Dashboard')]
class Dashboard extends Component
{
    use InteractsWithBusiness;

    #[Url]
    public string $period = 'this_month';

    #[Url]
    public string $granularity = 'daily';

    #[Url]
    public string $metric = 'all';

    #[Url]
    public string $customFrom = '';

    #[Url]
    public string $customTo = '';

    public function mount()
    {
        if (! $this->can('dashboard.view')) {
            foreach (['pos.use' => 'app.pos', 'kitchen.view' => 'app.kitchen', 'orders.view' => 'app.orders', 'products.view' => 'app.products'] as $p => $r) {
                if ($this->can($p) && ($r !== 'app.kitchen' || $this->business()->hasCapability('kitchen'))) {
                    return $this->redirectRoute($r, navigate: true);
                }
            }

            return $this->redirectRoute('app.support', navigate: true);
        }

        if (! in_array($this->period, ['today', 'this_week', 'last_7_days', 'last_30_days', 'last_90_days', 'this_month', 'this_year', 'custom'], true)) {
            $this->period = 'this_month';
        }
        if (! in_array($this->granularity, ['daily', 'weekly', 'monthly'], true)) {
            $this->granularity = 'daily';
        }
        if (! in_array($this->metric, ['all', 'revenue', 'expenses', 'orders'], true)) {
            $this->metric = 'all';
        }
        if ($this->customFrom === '') {
            $this->customFrom = now()->subDays(29)->toDateString();
        }
        if ($this->customTo === '') {
            $this->customTo = now()->toDateString();
        }
    }

    public function setPeriod(string $period): void
    {
        if (in_array($period, ['today', 'this_week', 'last_7_days', 'last_30_days', 'last_90_days', 'this_month', 'this_year', 'custom'], true)) {
            $this->period = $period;
        }
    }

    public function setGranularity(string $granularity): void
    {
        if (in_array($granularity, ['daily', 'weekly', 'monthly'], true)) {
            $this->granularity = $granularity;
        }
    }

    public function setMetric(string $metric): void
    {
        if (in_array($metric, ['all', 'revenue', 'expenses', 'orders'], true)) {
            $this->metric = $metric;
        }
    }

    private function resolvePeriod(): array
    {
        if ($this->period === 'custom') {
            try {
                $from = Carbon::parse($this->customFrom ?: now()->subDays(29)->toDateString())->startOfDay();
                $to = Carbon::parse($this->customTo ?: now()->toDateString())->endOfDay();
                if ($from->gt($to)) {
                    [$from, $to] = [$to->copy()->startOfDay(), $from->copy()->endOfDay()];
                }
                if ($from->diffInDays($to) > 366) {
                    $from = $to->copy()->subDays(365)->startOfDay();
                }

                return [$from, $to];
            } catch (\Throwable) {
                return ReportService::period('last_30_days');
            }
        }

        return ReportService::period($this->period);
    }

    /**
     * Computes percentage change vs previous period.
     *
     * @return array{percent: float, direction: string, label: string}
     */
    private function delta(int $current, int $previous): array
    {
        if ($previous === 0) {
            if ($current === 0) {
                return ['percent' => 0.0, 'direction' => 'flat', 'label' => '0.0%'];
            }

            return [
                'percent' => 100.0,
                'direction' => $current > 0 ? 'up' : 'down',
                'label' => $current > 0 ? '+100%' : '-100%',
            ];
        }

        $pct = round((($current - $previous) / abs($previous)) * 100, 1);
        $dir = $pct > 0 ? 'up' : ($pct < 0 ? 'down' : 'flat');
        $sign = $pct > 0 ? '+' : '';

        return [
            'percent' => $pct,
            'direction' => $dir,
            'label' => $sign.number_format($pct, 1).'%',
        ];
    }

    /**
     * Generates a compact SVG polyline path + area fill for KPI sparklines (84x28 viewBox).
     *
     * @param  list<int|float>  $values
     * @return array{line: string, area: string, hasData: bool}
     */
    private function sparkline(array $values): array
    {
        $vals = array_values($values);
        if (count($vals) < 2) {
            return ['line' => 'M 2 22 L 82 22', 'area' => '', 'hasData' => false];
        }
        $min = min($vals);
        $max = max($vals);
        $hasData = $max !== 0 || $min !== 0;
        $range = max(1, $max - $min);
        $w = 80;
        $h = 22;
        $n = count($vals);
        $pts = [];
        foreach ($vals as $i => $v) {
            $x = 2 + ($i / ($n - 1)) * $w;
            $y = $hasData ? (3 + $h - (($v - $min) / $range) * $h) : 20;
            $pts[] = [round($x, 2), round($y, 2)];
        }
        $line = 'M '.$pts[0][0].' '.$pts[0][1];
        for ($i = 1; $i < count($pts); $i++) {
            $line .= ' L '.$pts[$i][0].' '.$pts[$i][1];
        }
        $last = $pts[count($pts) - 1];
        $first = $pts[0];
        $area = $line.' L '.$last[0].' 27 L '.$first[0].' 27 Z';

        return ['line' => $line, 'area' => $area, 'hasData' => $hasData];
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

    private function formatAxisTick(float $value, string $currency, bool $isCount = false): string
    {
        if ($isCount) {
            return (string) round($value);
        }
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

    private function buildLineChart(array $series, string $currency, string $metric): array
    {
        $vw = 720.0;
        $vh = 278.0;
        $pad = ['top' => 20.0, 'right' => 16.0, 'bottom' => 32.0, 'left' => 56.0];
        $plotW = $vw - $pad['left'] - $pad['right'];
        $plotH = $vh - $pad['top'] - $pad['bottom'];
        $baselineY = $pad['top'] + $plotH;

        $isCount = $metric === 'orders';
        $showRevenue = $metric === 'all' || $metric === 'revenue';
        $showExpenses = $metric === 'all' || $metric === 'expenses';
        $showOrders = $metric === 'orders';

        $rawMax = 0.0;
        foreach ($series as $row) {
            if ($showOrders) {
                $rawMax = max($rawMax, (float) $row['orders']);
            } else {
                if ($showRevenue) {
                    $rawMax = max($rawMax, (float) $row['revenue']);
                }
                if ($showExpenses) {
                    $rawMax = max($rawMax, (float) $row['expenses']);
                }
            }
        }
        $hasData = $rawMax > 0;
        $maxVal = $isCount ? max(4.0, $this->niceMax($rawMax)) : $this->niceMax($rawMax);

        $yTicks = [];
        foreach ([0.0, 0.25, 0.5, 0.75, 1.0] as $frac) {
            $yTicks[] = [
                'y' => round($pad['top'] + $plotH * (1 - $frac), 2),
                'label' => $this->formatAxisTick($maxVal * $frac, $currency, $isCount),
            ];
        }

        $n = count($series);
        $labelStep = $n <= 8 ? 1 : (int) ceil($n / 7);
        $slotW = $plotW / max(1, $n);
        $revPts = [];
        $expPts = [];
        $ordPts = [];
        $points = [];

        foreach ($series as $i => $row) {
            $x = $n <= 1 ? ($pad['left'] + $plotW / 2) : ($pad['left'] + ($i / ($n - 1)) * $plotW);
            $revY = $pad['top'] + $plotH * (1 - min(1.0, max(0.0, $row['revenue'] / $maxVal)));
            $expY = $pad['top'] + $plotH * (1 - min(1.0, max(0.0, $row['expenses'] / $maxVal)));
            $ordY = $pad['top'] + $plotH * (1 - min(1.0, max(0.0, $row['orders'] / $maxVal)));
            $revPts[] = ['x' => $x, 'y' => $revY];
            $expPts[] = ['x' => $x, 'y' => $expY];
            $ordPts[] = ['x' => $x, 'y' => $ordY];

            $hitX = max($pad['left'], $x - $slotW / 2);
            $hitW = min($vw - $pad['right'], $x + $slotW / 2) - $hitX;

            $points[] = [
                'i' => $i,
                'x' => round($x, 2),
                'revY' => round($revY, 2),
                'expY' => round($expY, 2),
                'ordY' => round($ordY, 2),
                'hitX' => round($hitX, 2),
                'hitW' => round(max(6.0, $hitW), 2),
                'tooltipLeftPct' => round(max(15.0, min(85.0, ($x / $vw) * 100)), 1),
                'label' => $row['label'],
                'showLabel' => $i === 0 || $i === $n - 1 || ($i % $labelStep === 0),
                'revenueFmt' => $row['revenueFmt'],
                'expensesFmt' => $row['expensesFmt'],
                'netFmt' => $row['netFmt'],
                'orders' => $row['orders'],
            ];
        }

        return [
            'vw' => $vw,
            'vh' => $vh,
            'pad' => $pad,
            'plotH' => $plotH,
            'baselineY' => $baselineY,
            'hasData' => $hasData,
            'showRevenue' => $showRevenue,
            'showExpenses' => $showExpenses,
            'showOrders' => $showOrders,
            'yTicks' => $yTicks,
            'points' => $points,
            'revPath' => $this->smoothLinePath($revPts),
            'revArea' => $this->smoothAreaPath($revPts, $baselineY),
            'expPath' => $this->smoothLinePath($expPts),
            'expArea' => $this->smoothAreaPath($expPts, $baselineY),
            'ordPath' => $this->smoothLinePath($ordPts),
            'ordArea' => $this->smoothAreaPath($ordPts, $baselineY),
        ];
    }

    private function buildDonutChart(array $categories): array
    {
        $radius = 68.0;
        $strokeWidth = 22.0;
        $circumference = 2 * M_PI * $radius;
        $total = array_sum(array_column($categories, 'revenue'));
        $gap = count($categories) > 1 ? 3.0 : 0.0;
        $offset = 0.0;
        $segments = [];

        if ($total > 0) {
            foreach ($categories as $idx => $cat) {
                $frac = $cat['revenue'] / $total;
                $len = max(0.0, $frac * $circumference - $gap);
                $segments[] = array_merge($cat, [
                    'idx' => $idx,
                    'dashArray' => sprintf('%.2f %.2f', $len, max(0.0, $circumference - $len)),
                    'dashOffset' => sprintf('%.2f', -$offset),
                ]);
                $offset += $frac * $circumference;
            }
        }

        return [
            'radius' => $radius,
            'strokeWidth' => $strokeWidth,
            'segments' => $segments,
        ];
    }

    public function render(ReportService $reports, InventoryService $inventory)
    {
        $b = $this->business();
        $cur = $b->base_currency;
        $branchIds = $this->branchIds();
        [$from, $to] = $this->resolvePeriod();
        [$prevFrom, $prevTo] = ReportService::previousPeriod($this->period, $from, $to);

        $summary = $reports->summary($b, $from, $to, $branchIds);
        $prev = $reports->summary($b, $prevFrom, $prevTo, $branchIds);

        $customers = $reports->customerOverview($b, $from, $to, $branchIds);
        $prevCustomers = $reports->customerOverview($b, $prevFrom, $prevTo, $branchIds);
        $customerGrowth = $this->delta($customers['new'], $prevCustomers['new']);

        // Sparkline window (last 10 days up to $to)
        $sparkFrom = $to->copy()->subDays(9)->startOfDay();
        $sparkDaily = $reports->dailySeries($b, $sparkFrom, $to, $branchIds);
        $sparkCustomers = $reports->customerDailySeries($b, $sparkFrom, $to);

        $comparisonLabel = match ($this->period) {
            'today' => __('vs yesterday'),
            'last_7_days' => __('vs prior 7 days'),
            'last_30_days' => __('vs prior 30 days'),
            'this_month' => __('vs last month'),
            default => __('vs prior period'),
        };

        $kpis = [
            'sales' => [
                'title' => __('Total Sales'),
                'value' => Money::format($summary['revenue'], $cur),
                'prev' => Money::format($prev['revenue'], $cur),
                'delta' => $this->delta($summary['revenue'], $prev['revenue']),
                'spark' => $this->sparkline(array_column($sparkDaily, 'revenue')),
                'icon' => 'dollar-sign',
                'href' => $this->can('reports.view') ? route('app.reports') : null,
            ],
            'orders' => [
                'title' => __('Total Orders'),
                'value' => number_format($summary['orders']),
                'prev' => number_format($prev['orders']),
                'delta' => $this->delta($summary['orders'], $prev['orders']),
                'spark' => $this->sparkline(array_column($sparkDaily, 'orders')),
                'icon' => 'shopping-cart',
                'href' => $this->can('orders.view') ? route('app.orders') : null,
            ],
            'customers' => [
                'title' => __('Total Customers'),
                'value' => number_format($customers['total']),
                'prev' => __('+:n new', ['n' => $customers['new']]),
                'delta' => $customerGrowth,
                'spark' => $this->sparkline($sparkCustomers),
                'icon' => 'users',
                'href' => $this->can('customers.view') ? route('app.customers') : null,
            ],
            'gross_profit' => [
                'title' => __('Gross Profit'),
                'value' => Money::format($summary['gross_profit'], $cur),
                'prev' => Money::format($prev['gross_profit'], $cur),
                'delta' => $this->delta($summary['gross_profit'], $prev['gross_profit']),
                'spark' => $this->sparkline(array_column($sparkDaily, 'gross_profit')),
                'icon' => 'trending-up',
                'href' => null,
            ],
            'net_profit' => [
                'title' => __('Net Profit'),
                'value' => Money::format($summary['net_profit'], $cur),
                'prev' => Money::format($prev['net_profit'], $cur),
                'delta' => $this->delta($summary['net_profit'], $prev['net_profit']),
                'spark' => $this->sparkline(array_column($sparkDaily, 'net_profit')),
                'icon' => 'bar-chart-3',
                'href' => null,
            ],
        ];

        // Main Analytics: Revenue Overview (Daily / Weekly / Monthly + Metric Filter)
        $trendRaw = $reports->trendSeries($b, $from, $to, $this->granularity, $branchIds);
        $trendChart = array_map(fn ($row) => [
            'date' => $row['date'],
            'label' => $row['label'],
            'shortLabel' => $row['short_label'],
            'revenue' => $row['revenue'],
            'expenses' => $row['expenses'],
            'orders' => $row['orders'],
            'revenueFmt' => Money::format($row['revenue'], $cur),
            'expensesFmt' => Money::format($row['expenses'], $cur),
            'netFmt' => Money::format($row['revenue'] - $row['expenses'], $cur),
        ], $trendRaw);

        // Sales by Category Donut Chart (strictly green & gray shades)
        $categoriesRaw = $reports->salesByCategory($b, $from, $to, $branchIds);
        $catPalette = ['#168653', '#2D9A67', '#5EB88D', '#9FD4B8', '#747E78', '#B9C2BD'];
        $categoryChart = [];
        foreach (array_slice($categoriesRaw, 0, 6) as $i => $cat) {
            $categoryChart[] = [
                'name' => $cat['name'],
                'revenue' => $cat['revenue'],
                'revenueFmt' => Money::format($cat['revenue'], $cur),
                'qty' => $cat['qty'],
                'percent' => $cat['percent'],
                'color' => $catPalette[$i % count($catPalette)],
            ];
        }

        // Top Selling Products with thumbnails & previous-period growth %
        $topProductsRaw = $reports->topProducts($b, $from, $to, 'revenue', 6, $branchIds);
        $prevTopMap = collect($reports->topProducts($b, $prevFrom, $prevTo, 'revenue', 50, $branchIds))
            ->keyBy('product_id');
        $productIds = array_values(array_filter(array_column($topProductsRaw, 'product_id')));
        $productImages = $productIds
            ? Product::withoutGlobalScopes()->whereIn('id', $productIds)->pluck('image_path', 'id')
            : collect();

        $topProducts = array_map(function ($p) use ($cur, $prevTopMap, $productImages) {
            $prevRev = (int) ($prevTopMap[$p['product_id']]['revenue'] ?? 0);
            $imgPath = $productImages[$p['product_id']] ?? null;

            return [
                'product_id' => $p['product_id'],
                'name' => $p['name'],
                'image_url' => $imgPath ? Storage::disk('public')->url($imgPath) : null,
                'qty' => $p['qty'],
                'revenue' => $p['revenue'],
                'revenueFmt' => Money::format($p['revenue'], $cur),
                'growth' => $this->delta($p['revenue'], $prevRev),
            ];
        }, $topProductsRaw);

        // Recent Orders (within selected period; fallback to latest orders if period has none)
        $recentQuery = Order::query()
            ->when($branchIds, fn ($q) => $q->whereIn('branch_id', $branchIds))
            ->with(['table', 'customer', 'payments' => fn ($q) => $q->where('status', 'verified')->latest('id')]);

        $recent = (clone $recentQuery)
            ->whereBetween('created_at', [$from, $to])
            ->latest('id')
            ->limit(6)
            ->get();

        $recentFallback = false;
        if ($recent->isEmpty()) {
            $recent = $recentQuery->latest('id')->limit(6)->get();
            $recentFallback = $recent->isNotEmpty();
        }

        // Inventory Overview
        $invOverview = $reports->inventoryOverview($b, $branchIds);
        $invOverview['inventory_value_fmt'] = Money::format($invOverview['inventory_value'], $cur);

        $checklist = [
            ['done' => $b->products()->exists(), 'label' => __('Add your first product'), 'route' => 'app.products.create', 'perm' => 'products.manage'],
            ['done' => $b->hasOwnRate(), 'label' => __('Set your riel exchange rate'), 'route' => 'app.settings', 'perm' => 'settings.manage'],
            ['done' => (bool) $b->menu_published || ! $b->hasCapability('menu'), 'label' => __('Publish your digital menu'), 'route' => 'app.menu', 'perm' => 'menu.manage'],
            ['done' => $b->memberships()->count() > 1, 'label' => __('Invite your team'), 'route' => 'app.team', 'perm' => 'employees.manage'],
        ];

        return view('livewire.portal.dashboard', [
            'b' => $b,
            's' => $summary,
            'kpis' => $kpis,
            'comparisonLabel' => $comparisonLabel,
            'periodRangeLabel' => $from->isSameDay($to)
                ? $from->format('M j, Y')
                : $from->format('M j').' – '.$to->format('M j, Y'),
            'lineChart' => $this->buildLineChart($trendChart, $cur, $this->metric),
            'categoryChart' => $categoryChart,
            'donutChart' => $this->buildDonutChart($categoryChart),
            'categoryTotalFmt' => Money::format((int) collect($categoryChart)->sum('revenue'), $cur),
            'topProducts' => $topProducts,
            'recent' => $recent,
            'recentFallback' => $recentFallback,
            'openOrders' => Order::query()->when($branchIds, fn ($q) => $q->whereIn('branch_id', $branchIds))
                ->whereIn('status', ['new', 'accepted', 'preparing', 'ready'])->count(),
            'invOverview' => $invOverview,
            'lowStock' => $inventory->lowStock($b, $branchIds)->take(5),
            'customers' => $customers,
            'customerGrowth' => $customerGrowth,
            'debts' => $reports->debtTotals($b),
            'branches' => $b->branches()->count() > 1 ? $reports->branchBreakdown($b, $from, $to) : [],
            'checklist' => array_values(array_filter($checklist, fn ($c) => ! $c['done'] && $this->can($c['perm']))),
            'currencyCode' => $cur,
        ]);
    }
}
