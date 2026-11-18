<?php

namespace App\Services\Ai;

/** Whitelisted, argument-validated tools exposed to the model. */
class Tools
{
    public const PERIODS = ['today', 'yesterday', 'this_week', 'last_7_days', 'this_month', 'last_month'];

    public static function schema(): array
    {
        $period = ['type' => 'string', 'enum' => self::PERIODS];
        $fn = fn ($name, $desc, $props = [], $req = []) => ['type' => 'function', 'function' => [
            'name' => $name, 'description' => $desc,
            'parameters' => ['type' => 'object', 'properties' => (object) $props, 'required' => $req],
        ]];

        return [
            $fn('sales_summary', 'Revenue, cost of goods, gross profit, expenses and estimated net profit for a period.', ['period' => $period], ['period']),
            $fn('expense_summary', 'Expenses for a period grouped by category.', ['period' => $period], ['period']),
            $fn('top_products', 'Best-selling products for a period.', ['period' => $period,
                'metric' => ['type' => 'string', 'enum' => ['revenue', 'quantity', 'profit']], 'limit' => ['type' => 'integer', 'minimum' => 1, 'maximum' => 10]], ['period']),
            $fn('low_stock', 'Products at or below their low-stock threshold.'),
            $fn('restock_suggestions', 'Forecast of what to reorder based on recent sales velocity.'),
            $fn('customer_debts', 'Outstanding customer credit (debt book) totals and largest balances.'),
            $fn('recent_orders', 'Most recent orders.', ['limit' => ['type' => 'integer', 'minimum' => 1, 'maximum' => 10]]),
        ];
    }

    public static function run(BusinessData $data, string $name, array $args): array
    {
        $period = in_array($args['period'] ?? null, self::PERIODS, true) ? $args['period'] : 'today';
        $limit = max(1, min(10, (int) ($args['limit'] ?? 5)));

        return match ($name) {
            'sales_summary' => $data->salesSummary($period),
            'expense_summary' => $data->expenseSummary($period),
            'top_products' => $data->topProducts($period, in_array($args['metric'] ?? '', ['revenue', 'quantity', 'profit'], true) ? $args['metric'] : 'revenue', $limit),
            'low_stock' => $data->lowStock(),
            'restock_suggestions' => $data->restockSuggestions(),
            'customer_debts' => $data->debts(),
            'recent_orders' => $data->recentOrders($limit),
            default => ['error' => 'Unknown tool'],
        };
    }
}
