<?php

namespace App\Services\Ai;

/**
 * Fixed SAMPLE dataset for the public AI demo. It is a fictional shop and is
 * never connected to any merchant's records.
 */
class DemoBusinessData implements BusinessData
{
    public function label(): string
    {
        return 'Sokha Coffee & Num Pang (sample data)';
    }

    public function isDemo(): bool
    {
        return true;
    }

    public function salesSummary(string $period): array
    {
        $p = [
            'today' => ['orders' => 46, 'rev' => 187.50, 'cogs' => 71.20, 'exp' => 24.00],
            'yesterday' => ['orders' => 52, 'rev' => 214.25, 'cogs' => 80.10, 'exp' => 31.50],
            'this_week' => ['orders' => 248, 'rev' => 1012.75, 'cogs' => 386.40, 'exp' => 196.00],
            'last_7_days' => ['orders' => 331, 'rev' => 1349.00, 'cogs' => 512.90, 'exp' => 251.50],
            'this_month' => ['orders' => 1196, 'rev' => 4872.50, 'cogs' => 1851.55, 'exp' => 1310.00],
            'last_month' => ['orders' => 1402, 'rev' => 5690.00, 'cogs' => 2162.20, 'exp' => 1495.00],
        ][$period] ?? null;
        if (! $p) {
            return ['no_data' => true, 'message' => 'Unknown period.'];
        }
        $gross = $p['rev'] - $p['cogs'];

        return ['data_notice' => 'SAMPLE DEMO DATA', 'period' => $period, 'completed_orders' => $p['orders'],
            'revenue' => $this->m($p['rev']), 'cost_of_goods' => $this->m($p['cogs']), 'gross_profit' => $this->m($gross),
            'expenses' => $this->m($p['exp']), 'estimated_net_profit' => $this->m($gross - $p['exp']),
            'average_order' => $this->m($p['rev'] / $p['orders'])];
    }

    public function expenseSummary(string $period): array
    {
        $total = $this->salesSummary($period)['expenses'] ?? '$0.00';

        return ['data_notice' => 'SAMPLE DEMO DATA', 'period' => $period, 'total' => $total, 'by_category' => [
            ['category' => 'Ingredients & stock', 'share' => '58%'], ['category' => 'Utilities', 'share' => '17%'],
            ['category' => 'Salaries', 'share' => '15%'], ['category' => 'Other', 'share' => '10%']]];
    }

    public function topProducts(string $period, string $metric, int $limit): array
    {
        $rows = [
            ['name' => 'Iced milk coffee', 'quantity' => 412, 'revenue' => 618.00, 'gross_profit' => 391.40],
            ['name' => 'Num pang sandwich', 'quantity' => 236, 'revenue' => 590.00, 'gross_profit' => 283.20],
            ['name' => 'Green milk tea', 'quantity' => 198, 'revenue' => 346.50, 'gross_profit' => 231.70],
            ['name' => 'Latte', 'quantity' => 121, 'revenue' => 272.25, 'gross_profit' => 166.10],
            ['name' => 'Lemon tea', 'quantity' => 143, 'revenue' => 178.75, 'gross_profit' => 128.70],
        ];
        $key = ['quantity' => 'quantity', 'profit' => 'gross_profit'][$metric] ?? 'revenue';
        usort($rows, fn ($a, $b) => $b[$key] <=> $a[$key]);
        $rows = array_map(fn ($r) => ['name' => $r['name'], 'quantity' => $r['quantity'], 'revenue' => $this->m($r['revenue']), 'gross_profit' => $this->m($r['gross_profit'])], $rows);

        return ['data_notice' => 'SAMPLE DEMO DATA', 'period' => $period, 'ranked_by' => $metric, 'products' => array_slice($rows, 0, $limit)];
    }

    public function lowStock(): array
    {
        return ['data_notice' => 'SAMPLE DEMO DATA', 'items' => [
            ['name' => 'Condensed milk (can)', 'stock' => 4, 'threshold' => 12],
            ['name' => 'Baguette', 'stock' => 9, 'threshold' => 20],
            ['name' => 'Coffee beans 1kg', 'stock' => 2, 'threshold' => 3]]];
    }

    public function debts(): array
    {
        return ['data_notice' => 'SAMPLE DEMO DATA', 'outstanding_total' => '$86.50', 'customers_with_debt' => 4, 'overdue_total' => '$32.00',
            'largest' => [['customer' => 'Dara', 'owes' => '$32.00', 'due' => null, 'overdue' => true], ['customer' => 'Srey Pov', 'owes' => '$27.50', 'due' => null, 'overdue' => false]]];
    }

    public function recentOrders(int $limit): array
    {
        return array_slice([
            ['number' => '#1046', 'channel' => 'qr', 'status' => 'preparing', 'total' => '$4.75'],
            ['number' => '#1045', 'channel' => 'pos', 'status' => 'completed', 'total' => '$2.50'],
            ['number' => '#1044', 'channel' => 'online', 'status' => 'ready', 'total' => '$9.25'],
        ], 0, $limit);
    }

    public function restockSuggestions(): array
    {
        return ['data_notice' => 'SAMPLE DEMO DATA', 'method' => 'Average daily units sold over the last 14 days, covering the next 7 days.', 'items' => [
            ['name' => 'Condensed milk (can)', 'stock' => 4, 'per_day' => 6.5, 'days_left' => 0.6, 'suggest' => 42],
            ['name' => 'Baguette', 'stock' => 9, 'per_day' => 16.9, 'days_left' => 0.5, 'suggest' => 110],
            ['name' => 'Coffee beans 1kg', 'stock' => 2, 'per_day' => 0.6, 'days_left' => 3.3, 'suggest' => 3]]];
    }

    private function m(float $usd): string
    {
        return '$'.number_format($usd, 2);
    }
}
