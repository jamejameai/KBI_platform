<?php

namespace App\Services\Ai;

/**
 * Deterministic answers from the same tools when no AI provider is available,
 * so the assistant keeps working (in Khmer or English) without inventing data.
 */
class OfflineResponder
{
    private const INTENTS = [
        'restock' => ['reorder', 'restock', 'should i buy', 'forecast', 'ទិញចូល', 'បញ្ជាទិញ', 'ទិញបន្ថែម'],
        'low_stock' => ['stock', 'inventory', 'running out', 'ស្តុក', 'អស់', 'សល់'],
        'top' => ['best', 'top', 'popular', 'most profit', 'profitable', 'ដាច់', 'ពេញនិយម', 'ចំណេញច្រើន'],
        'debts' => ['debt', 'owe', 'credit', 'ជំពាក់', 'បំណុល'],
        'summary' => ['summary', 'summarize', 'summarise', 'performance', 'overview', 'how is', 'សង្ខេប', 'លទ្ធផល'],
        'expenses' => ['spend', 'spent', 'expense', 'cost', 'ចំណាយ'],
        'sales' => ['sale', 'sold', 'revenue', 'sell', 'income', 'profit', 'លក់', 'ចំណូល', 'ចំណេញ', 'ខាត'],
        'orders' => ['order', 'ការកុម្ម៉ង់', 'កុម្ម៉ង់'],
    ];

    public static function isKhmer(string $s): bool
    {
        return (bool) preg_match('/\p{Khmer}/u', $s);
    }

    public static function period(string $q): string
    {
        $q = mb_strtolower($q);

        return match (true) {
            str_contains($q, 'yesterday') || str_contains($q, 'ម្សិលមិញ') => 'yesterday',
            str_contains($q, 'last month') || str_contains($q, 'ខែមុន') => 'last_month',
            str_contains($q, 'month') || str_contains($q, 'ខែ') => 'this_month',
            str_contains($q, '7 days') || str_contains($q, '៧ថ្ងៃ') || str_contains($q, '7 ថ្ងៃ') => 'last_7_days',
            str_contains($q, 'week') || str_contains($q, 'សប្តាហ៍') || str_contains($q, 'អាទិត្យ') => 'this_week',
            default => 'today',
        };
    }

    public function answer(BusinessData $data, string $question): array
    {
        $q = mb_strtolower($question);
        $km = self::isKhmer($question);
        $intent = null;
        foreach (self::INTENTS as $name => $words) {
            foreach ($words as $w) {
                if (str_contains($q, $w)) {
                    $intent = $name;
                    break 2;
                }
            }
        }
        $period = self::period($q);
        $pl = $this->periodLabel($period, $km);
        $notice = $data->isDemo() ? ($km ? "\n\n(ទិន្នន័យគំរូសម្រាប់បង្ហាញ)" : "\n\n(Sample demo data)") : '';

        $text = match ($intent) {
            'sales', 'summary' => $this->sales($data->salesSummary($period), $pl, $km, $intent === 'summary' ? $data : null),
            'expenses' => $this->expenses($data->expenseSummary($period), $pl, $km),
            'top' => $this->top($data->topProducts($period, str_contains($q, 'profit') || str_contains($q, 'ចំណេញ') ? 'profit' : 'quantity', 5), $pl, $km),
            'low_stock' => $this->low($data->lowStock(), $km),
            'restock' => $this->restock($data->restockSuggestions(), $km),
            'debts' => $this->debts($data->debts(), $km),
            'orders' => $this->orders($data->recentOrders(5), $km),
            default => $km
                ? 'ខ្ញុំអាចឆ្លើយអំពី ការលក់ ចំណាយ ចំណេញ ទំនិញលក់ដាច់ ស្តុកជិតអស់ និងបំណុលអតិថិជន។ ឧទាហរណ៍៖ «ថ្ងៃនេះលក់បានប៉ុន្មាន?»'
                : 'I can answer questions about sales, expenses, profit, best sellers, low stock, restocking and customer debts. Try: “How much did I sell today?”',
        };

        return ['text' => $text.$notice, 'intent' => $intent];
    }

    private function periodLabel(string $p, bool $km): string
    {
        $labels = ['today' => ['today', 'ថ្ងៃនេះ'], 'yesterday' => ['yesterday', 'ម្សិលមិញ'], 'this_week' => ['this week', 'សប្តាហ៍នេះ'],
            'last_7_days' => ['in the last 7 days', 'ក្នុង៧ថ្ងៃចុងក្រោយ'], 'this_month' => ['this month', 'ខែនេះ'], 'last_month' => ['last month', 'ខែមុន']];

        return $labels[$p][$km ? 1 : 0];
    }

    private function sales(array $s, string $pl, bool $km, ?BusinessData $more): string
    {
        if (! empty($s['no_data'])) {
            return $km ? "មិនទាន់មានការលក់ ឬចំណាយត្រូវបានកត់ត្រា{$pl}ទេ។" : "No sales or expenses have been recorded {$pl} yet.";
        }
        $t = $km
            ? "{$pl} អ្នកលក់បាន {$s['revenue']} ពីការកុម្ម៉ង់ {$s['completed_orders']}។\n• ចំណេញដុល (ប៉ាន់ស្មាន)៖ {$s['gross_profit']}\n• ចំណាយ៖ {$s['expenses']}\n• ចំណេញសុទ្ធ (ប៉ាន់ស្មាន)៖ {$s['estimated_net_profit']}"
            : "You sold {$s['revenue']} {$pl} across {$s['completed_orders']} completed orders.\n• Gross profit (est.): {$s['gross_profit']}\n• Expenses: {$s['expenses']}\n• Net profit (est.): {$s['estimated_net_profit']}";
        if ($more) {
            $top = $more->topProducts('today', 'quantity', 1)['products'][0] ?? null;
            $low = count($more->lowStock()['items'] ?? []);
            if ($top) {
                $t .= $km ? "\n• លក់ដាច់ជាងគេ៖ {$top['name']} ({$top['quantity']})" : "\n• Best seller: {$top['name']} ({$top['quantity']} sold)";
            }
            if ($low) {
                $t .= $km ? "\n• ទំនិញ {$low} មុខ ជិតអស់ស្តុក" : "\n• {$low} item(s) are low on stock";
            }
        }

        return $t;
    }

    private function expenses(array $s, string $pl, bool $km): string
    {
        if (! empty($s['no_data'])) {
            return $km ? "មិនមានចំណាយត្រូវបានកត់ត្រា{$pl}ទេ។" : "No expenses were recorded {$pl}.";
        }
        $lines = collect($s['by_category'])->take(4)->map(fn ($c) => '• '.$c['category'].': '.($c['total'] ?? $c['share']))->implode("\n");

        return ($km ? "ចំណាយសរុប{$pl}៖ {$s['total']}\n" : "You spent {$s['total']} {$pl}.\n").$lines;
    }

    private function top(array $s, string $pl, bool $km): string
    {
        if (! empty($s['no_data'])) {
            return $km ? "មិនមានការលក់ផលិតផល{$pl}ទេ។" : "No product sales recorded {$pl}.";
        }
        $lines = collect($s['products'])->values()->map(fn ($p, $i) => ($i + 1).". {$p['name']} — {$p['quantity']} · {$p['revenue']}")->implode("\n");

        return ($km ? "ផលិតផលលក់ដាច់ជាងគេ{$pl}៖\n" : "Best sellers {$pl}:\n").$lines;
    }

    private function low(array $s, bool $km): string
    {
        if (empty($s['items'])) {
            return $km ? 'គ្មានទំនិញណាជិតអស់ស្តុកទេ។' : 'Nothing is at or below its low-stock level.';
        }
        $lines = collect($s['items'])->map(fn ($i) => "• {$i['name']}: {$i['stock']} (min {$i['threshold']})")->implode("\n");

        return ($km ? "ទំនិញជិតអស់ស្តុក៖\n" : "Low on stock:\n").$lines;
    }

    private function restock(array $s, bool $km): string
    {
        if (empty($s['items'])) {
            return $km ? 'មិនទាន់មានទិន្នន័យលក់គ្រប់គ្រាន់ ដើម្បីព្យាករណ៍ការទិញចូលទេ។' : 'There is not enough recent sales data to forecast restocking yet.';
        }
        $lines = collect($s['items'])->take(6)->map(fn ($i) => "• {$i['name']}: ".($km ? "គួរទិញ {$i['suggest']}" : "reorder {$i['suggest']}")." ({$i['stock']} ".($km ? 'នៅសល់' : 'left').')')->implode("\n");

        return ($km ? "ការណែនាំទិញចូល (សម្រាប់ ៧ថ្ងៃ)៖\n" : "Suggested reorders (7 days of cover):\n").$lines;
    }

    private function debts(array $s, bool $km): string
    {
        $t = $km ? "អតិថិជនជំពាក់សរុប {$s['outstanding_total']} ({$s['customers_with_debt']} នាក់), ហួសកំណត់ {$s['overdue_total']}។"
            : "Customers owe {$s['outstanding_total']} in total ({$s['customers_with_debt']} customers); {$s['overdue_total']} is overdue.";
        foreach (array_slice($s['largest'] ?? [], 0, 3) as $d) {
            $t .= "\n• {$d['customer']}: {$d['owes']}";
        }

        return $t;
    }

    private function orders(array $rows, bool $km): string
    {
        if (! $rows) {
            return $km ? 'មិនទាន់មានការកុម្ម៉ង់ទេ។' : 'There are no orders yet.';
        }

        return ($km ? "ការកុម្ម៉ង់ចុងក្រោយ៖\n" : "Latest orders:\n").collect($rows)->map(fn ($o) => "• {$o['number']} · {$o['status']} · {$o['total']}")->implode("\n");
    }
}
