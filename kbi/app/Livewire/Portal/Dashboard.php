<?php

namespace App\Livewire\Portal;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Order;
use App\Services\InventoryService;
use App\Services\ReportService;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;

#[Layout('components.layouts.portal')]
#[Title('Dashboard')]
class Dashboard extends Component
{
    use InteractsWithBusiness;

    public const VALID_PERIODS = [
        'today',
        'yesterday',
        'this_week',
        'last_7_days',
        'this_month',
        'last_month',
        'last_30_days',
        'last_90_days',
        'this_year',
        'custom',
    ];

    #[Url]
    public string $period = 'today';

    #[Url(except: '')]
    public string $from = '';

    #[Url(except: '')]
    public string $to = '';

    public function mount()
    {
        if (! $this->can('dashboard.view')) {
            // Staff land on the first module they can use.
            foreach (['pos.use' => 'app.pos', 'kitchen.view' => 'app.kitchen', 'orders.view' => 'app.orders', 'products.view' => 'app.products'] as $p => $r) {
                if ($this->can($p) && ($r !== 'app.kitchen' || $this->business()->hasCapability('kitchen'))) {
                    return $this->redirectRoute($r, navigate: true);
                }
            }

            return $this->redirectRoute('app.support', navigate: true);
        }
        if (! in_array($this->period, self::VALID_PERIODS, true)) {
            $this->period = 'today';
        }
    }

    public function updatedPeriod(string $value): void
    {
        if (! in_array($value, self::VALID_PERIODS, true)) {
            $this->period = 'today';

            return;
        }
        if ($value === 'custom' && ($this->from === '' || $this->to === '')) {
            $this->from = now()->subDays(13)->toDateString();
            $this->to = now()->toDateString();
        }
    }

    public function setPeriod(string $period): void
    {
        $this->period = $period;
        $this->updatedPeriod($period);
    }

    public function render(ReportService $reports, InventoryService $inventory)
    {
        $b = $this->business();
        $branchIds = $this->branchIds();
        $effectivePeriod = in_array($this->period, self::VALID_PERIODS, true) ? $this->period : 'today';
        if ($effectivePeriod === 'custom' && (! strtotime($this->from) || ! strtotime($this->to) || $this->from > $this->to)) {
            $effectivePeriod = 'this_month';
        }

        [$from, $to] = ReportService::period($effectivePeriod, $this->from ?: null, $this->to ?: null);
        if ($from->diffInDays($to) > 366) {
            $from = $to->copy()->subDays(366)->startOfDay();
        }

        $summary = $reports->summary($b, $from, $to, $branchIds);
        [$prevFrom, $prevTo] = ReportService::previousPeriod($from, $to);
        $previous = $reports->summary($b, $prevFrom, $prevTo, $branchIds);
        $revenueDelta = $previous['revenue'] > 0
            ? round((($summary['revenue'] - $previous['revenue']) / $previous['revenue']) * 100, 1)
            : null;
        $profitMargin = $summary['revenue'] > 0
            ? round(($summary['net_profit'] / $summary['revenue']) * 100, 1)
            : null;

        $chart = $reports->chartSeries($b, $from, $to, $branchIds);
        $channels = $reports->channelBreakdown($b, $from, $to, $branchIds);
        $methods = $reports->paymentMethods($b, $from, $to, $branchIds);

        $checklist = [
            ['done' => $b->products()->exists(), 'label' => __('Add your first product'), 'route' => 'app.products.create', 'perm' => 'products.manage'],
            ['done' => $b->hasOwnRate(), 'label' => __('Set your riel exchange rate'), 'route' => 'app.settings', 'perm' => 'settings.manage'],
            ['done' => (bool) $b->menu_published || ! $b->hasCapability('menu'), 'label' => __('Publish your digital menu'), 'route' => 'app.menu', 'perm' => 'menu.manage'],
            ['done' => $b->memberships()->count() > 1, 'label' => __('Invite your team'), 'route' => 'app.team', 'perm' => 'employees.manage'],
        ];

        $periodLabel = match ($effectivePeriod) {
            'today' => __('Daily'),
            'yesterday' => __('Yesterday'),
            'this_week' => __('This week'),
            'last_7_days' => __('Last 7 days'),
            'this_month' => __('This month'),
            'last_month' => __('Last month'),
            'last_30_days' => __('Last 30 days'),
            'last_90_days' => __('Last 90 days'),
            'this_year' => __('This year'),
            'custom' => __('Custom range'),
            default => __('Daily'),
        };

        $rangeLabel = $from->isSameDay($to)
            ? local_time($from, 'D, j M Y')
            : local_time($from, 'j M Y').' – '.local_time($to, 'j M Y');

        return view('livewire.portal.dashboard', [
            'b' => $b,
            's' => $summary,
            'previous' => $previous,
            'revenueDelta' => $revenueDelta,
            'profitMargin' => $profitMargin,
            'chart' => $chart,
            'channels' => $channels,
            'methods' => $methods,
            'effectivePeriod' => $effectivePeriod,
            'periodLabel' => $periodLabel,
            'rangeLabel' => $rangeLabel,
            'fromDate' => $from,
            'toDate' => $to,
            'debts' => $reports->debtTotals($b),
            'lowStock' => $inventory->lowStock($b, $branchIds)->take(6),
            'recent' => Order::query()->when($branchIds, fn ($q) => $q->whereIn('branch_id', $branchIds))
                ->with('table')->latest('id')->limit(6)->get(),
            'openOrders' => Order::query()->when($branchIds, fn ($q) => $q->whereIn('branch_id', $branchIds))
                ->whereIn('status', ['new', 'accepted', 'preparing', 'ready'])->count(),
            'branches' => $b->branches()->count() > 1 ? $reports->branchBreakdown($b, $from, $to) : [],
            'checklist' => array_values(array_filter($checklist, fn ($c) => ! $c['done'] && $this->can($c['perm']))),
        ]);
    }
}
