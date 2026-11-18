<?php

namespace App\Services\Ai;

/**
 * The only data the assistant can see. Implementations return small,
 * pre-aggregated, already-formatted facts — never raw tables or SQL access.
 */
interface BusinessData
{
    public function label(): string;

    public function isDemo(): bool;

    public function salesSummary(string $period): array;

    public function expenseSummary(string $period): array;

    public function topProducts(string $period, string $metric, int $limit): array;

    public function lowStock(): array;

    public function debts(): array;

    public function recentOrders(int $limit): array;

    public function restockSuggestions(): array;
}
