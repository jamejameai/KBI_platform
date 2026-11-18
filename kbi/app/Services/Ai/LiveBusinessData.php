<?php

namespace App\Services\Ai;

use App\Models\Business;
use App\Models\CustomerDebt;
use App\Models\Expense;
use App\Models\Order;
use App\Services\InventoryService;
use App\Services\ReportService;

/** Authorised, tenant-scoped facts for one business (optionally limited to branches). */
class LiveBusinessData implements BusinessData
{
    public function __construct(private Business $b, private ?array $branchIds, private ReportService $reports, private InventoryService $inventory) {}

    private function m(int $minor): string
    {
        return money($minor, $this->b->base_currency);
    }

    public function label(): string
    {
        return $this->b->name;
    }

    public function isDemo(): bool
    {
        return false;
    }

    public function salesSummary(string $period): array
    {
        [$from, $to] = ReportService::period($period);
        $s = $this->reports->summary($this->b, $from, $to, $this->branchIds);
        if ($s['orders'] === 0 && $s['expenses'] === 0) {
            return ['period' => $period, 'no_data' => true, 'message' => 'No completed sales or expenses recorded in this period.'];
        }

        return [
            'period' => $period, 'from' => $from->toDateString(), 'to' => $to->toDateString(),
            'completed_orders' => $s['orders'], 'revenue' => $this->m($s['revenue']), 'refunds' => $this->m($s['refunds']),
            'net_revenue' => $this->m($s['net_revenue']), 'cost_of_goods' => $this->m($s['cogs']),
            'gross_profit' => $this->m($s['gross_profit']), 'expenses' => $this->m($s['expenses']),
            'estimated_net_profit' => $this->m($s['net_profit']), 'average_order' => $this->m($s['avg_order']),
            'profit_note' => $s['cost_data_incomplete'] ? 'Some sold products have no cost recorded, so profit is overstated.' : 'Profit is an estimate from recorded costs and expenses.',
        ];
    }

    public function expenseSummary(string $period): array
    {
        [$from, $to] = ReportService::period($period);
        $rows = Expense::withoutGlobalScopes()->where('expenses.business_id', $this->b->id)->whereNull('voided_at')
            ->whereBetween('spent_on', [$from->toDateString(), $to->toDateString()])
            ->leftJoin('expense_categories', 'expense_categories.id', '=', 'expenses.expense_category_id')
            ->groupBy('expense_categories.name_en')->selectRaw('expense_categories.name_en cat, SUM(base_amount_minor) total, COUNT(*) c')
            ->orderByDesc('total')->get();
        if ($rows->isEmpty()) {
            return ['period' => $period, 'no_data' => true, 'message' => 'No expenses recorded in this period.'];
        }

        return ['period' => $period, 'total' => $this->m((int) $rows->sum('total')),
            'by_category' => $rows->map(fn ($r) => ['category' => $r->cat ?? 'Uncategorised', 'total' => $this->m((int) $r->total), 'entries' => (int) $r->c])->all()];
    }

    public function topProducts(string $period, string $metric, int $limit): array
    {
        [$from, $to] = ReportService::period($period);
        $rows = $this->reports->topProducts($this->b, $from, $to, $metric, $limit, $this->branchIds);
        if (! $rows) {
            return ['period' => $period, 'no_data' => true, 'message' => 'No product sales recorded in this period.'];
        }

        return ['period' => $period, 'ranked_by' => $metric, 'products' => array_map(fn ($r) => ['name' => $r['name_en'],
            'quantity' => $r['qty'], 'revenue' => $this->m($r['revenue']), 'gross_profit' => $this->m($r['profit'])], $rows)];
    }

    public function lowStock(): array
    {
        $rows = $this->inventory->lowStock($this->b, $this->branchIds);
        if ($rows->isEmpty()) {
            return ['items' => [], 'message' => 'No tracked product is at or below its low-stock threshold.'];
        }

        return ['items' => $rows->take(15)->map(fn ($v) => ['name' => $v->label(), 'stock' => (int) $v->stock, 'threshold' => $v->low_stock_threshold])->values()->all()];
    }

    public function debts(): array
    {
        $t = $this->reports->debtTotals($this->b);
        $top = CustomerDebt::withoutGlobalScopes()->where('business_id', $this->b->id)->where('status', 'open')
            ->with(['customer' => fn ($q) => $q->withoutGlobalScopes()])->get()
            ->sortByDesc(fn ($d) => $d->remainingMinor())->take(5)
            ->map(fn ($d) => ['customer' => $d->customer->name, 'owes' => $this->m($d->remainingMinor()), 'due' => $d->due_date?->toDateString(), 'overdue' => $d->isOverdue()])->values()->all();

        return ['outstanding_total' => $this->m($t['outstanding']), 'customers_with_debt' => $t['customers'], 'overdue_total' => $this->m($t['overdue']), 'largest' => $top];
    }

    public function recentOrders(int $limit): array
    {
        return Order::withoutGlobalScopes()->where('business_id', $this->b->id)
            ->when($this->branchIds, fn ($q) => $q->whereIn('branch_id', $this->branchIds))
            ->latest('id')->limit($limit)->get()
            ->map(fn ($o) => ['number' => $o->displayNumber(), 'channel' => $o->channel, 'status' => $o->status->value,
                'total' => $this->m($o->total_minor), 'payment' => $o->payment_status, 'at' => $o->created_at->format('Y-m-d H:i')])->all();
    }

    public function restockSuggestions(): array
    {
        $rows = $this->reports->restockSuggestions($this->b);

        return $rows ? ['method' => 'Average daily units sold over the last 14 days, covering the next 7 days.', 'items' => array_slice($rows, 0, 10)]
            : ['items' => [], 'message' => 'Not enough recent sales of stock-tracked products to forecast.'];
    }
}
