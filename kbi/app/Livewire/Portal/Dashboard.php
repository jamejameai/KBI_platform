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

    #[Url]
    public string $period = 'today';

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
        if (! in_array($this->period, ['today', 'last_7_days', 'this_month'], true)) {
            $this->period = 'today';
        }
    }

    public function render(ReportService $reports, InventoryService $inventory)
    {
        $b = $this->business();
        $branchIds = $this->branchIds();
        [$from, $to] = ReportService::period($this->period);
        $summary = $reports->summary($b, $from, $to, $branchIds);
        [$cFrom, $cTo] = [now()->subDays(13)->startOfDay(), now()->endOfDay()];

        $checklist = [
            ['done' => $b->products()->exists(), 'label' => __('Add your first product'), 'route' => 'app.products.create', 'perm' => 'products.manage'],
            ['done' => $b->hasOwnRate(), 'label' => __('Set your riel exchange rate'), 'route' => 'app.settings', 'perm' => 'settings.manage'],
            ['done' => (bool) $b->menu_published || ! $b->hasCapability('menu'), 'label' => __('Publish your digital menu'), 'route' => 'app.menu', 'perm' => 'menu.manage'],
            ['done' => $b->memberships()->count() > 1, 'label' => __('Invite your team'), 'route' => 'app.team', 'perm' => 'employees.manage'],
        ];

        return view('livewire.portal.dashboard', [
            'b' => $b,
            's' => $summary,
            'series' => $reports->dailySeries($b, $cFrom, $cTo, $branchIds),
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
