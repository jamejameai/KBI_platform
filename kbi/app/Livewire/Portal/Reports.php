<?php

namespace App\Livewire\Portal;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Expense;
use App\Services\ReportService;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;

#[Layout('components.layouts.portal')]
#[Title('Reports')]
class Reports extends Component
{
    use InteractsWithBusiness;

    protected string $permission = 'reports.view';

    #[Url]
    public string $period = 'this_month';

    #[Url(except: '')]
    public string $from = '';

    #[Url(except: '')]
    public string $to = '';

    #[Url(except: 'revenue')]
    public string $rank = 'revenue';

    public function render(ReportService $reports)
    {
        $b = $this->business();
        $valid = ['today', 'yesterday', 'this_week', 'last_7_days', 'last_30_days', 'last_90_days', 'this_month', 'last_month', 'this_year', 'custom'];
        $period = in_array($this->period, $valid, true) ? $this->period : 'this_month';
        if ($period === 'custom' && (! strtotime($this->from) || ! strtotime($this->to) || $this->from > $this->to)) {
            $period = 'this_month';
        }
        [$from, $to] = ReportService::period($period, $this->from ?: null, $this->to ?: null);
        if ($from->diffInDays($to) > 366) {
            $from = $to->copy()->subDays(366)->startOfDay();
        }
        $branchIds = $this->branchIds();

        return view('livewire.portal.reports', [
            'b' => $b,
            's' => $reports->summary($b, $from, $to, $branchIds),
            'series' => $reports->dailySeries($b, $from, $to, $branchIds),
            'chart' => $reports->chartSeries($b, $from, $to, $branchIds),
            'top' => $reports->topProducts($b, $from, $to, in_array($this->rank, ['revenue', 'quantity', 'profit'], true) ? $this->rank : 'revenue', 10, $branchIds),
            'methods' => $reports->paymentMethods($b, $from, $to, $branchIds),
            'branches' => $b->branches()->count() > 1 ? $reports->branchBreakdown($b, $from, $to) : [],
            'expenseCats' => Expense::query()->whereNull('voided_at')->whereBetween('spent_on', [$from->toDateString(), $to->toDateString()])
                ->leftJoin('expense_categories', 'expense_categories.id', '=', 'expenses.expense_category_id')
                ->groupBy('expense_categories.name_en', 'expense_categories.name_km')
                ->selectRaw('expense_categories.name_en, expense_categories.name_km, SUM(expenses.base_amount_minor) total')->orderByDesc('total')->get(),
            'debts' => $reports->debtTotals($b),
            'fromDate' => $from, 'toDate' => $to, 'effectivePeriod' => $period,
            'canExport' => $this->can('reports.export'),
        ]);
    }
}
