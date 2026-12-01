<?php

namespace App\Http\Controllers;

use App\Services\ProductService;
use App\Services\ReportService;
use App\Support\Money;
use Illuminate\Http\Request;

/**
 * Exports stay available on every plan, including lapsed subscriptions:
 * owners can always take their data with them.
 */
class ExportController extends Controller
{
    public function products(ProductService $products)
    {
        return $products->exportCsv(tenant());
    }

    public function report(Request $request, ReportService $reports)
    {
        $data = $request->validate([
            'period' => ['required', 'in:today,yesterday,this_week,last_7_days,last_30_days,last_90_days,this_month,last_month,this_year,custom'],
            'from' => ['nullable', 'date', 'required_if:period,custom'],
            'to' => ['nullable', 'date', 'after_or_equal:from', 'required_if:period,custom'],
        ]);
        $b = tenant();
        $branchIds = $request->user()->membershipFor($b)->branchIds();
        [$from, $to] = ReportService::period($data['period'], $data['from'] ?? null, $data['to'] ?? null);
        $s = $reports->summary($b, $from, $to, $branchIds);
        $series = $reports->dailySeries($b, $from, $to, $branchIds);
        $top = $reports->topProducts($b, $from, $to, 'revenue', 20, $branchIds);
        $cur = $b->base_currency;
        $fmt = fn (int $m) => Money::toDecimalString($m, $cur);
        $name = "report-{$b->slug}-{$from->toDateString()}-{$to->toDateString()}.csv";

        return response()->streamDownload(function () use ($s, $series, $top, $fmt, $b, $cur) {
            $out = fopen('php://output', 'w');
            fwrite($out, "\xEF\xBB\xBF");
            fputcsv($out, ['KBI report', $b->name, 'Currency: '.$cur]);
            fputcsv($out, ['Period', $s['from']->toDateString(), $s['to']->toDateString()]);
            fputcsv($out, ['Note', 'Profit figures are estimates based on recorded costs and expenses.']);
            fputcsv($out, []);
            foreach (['orders' => 'Completed orders', 'revenue' => 'Revenue (excl. tax)', 'refunds' => 'Refunds',
                'net_revenue' => 'Net revenue', 'cogs' => 'Cost of goods sold', 'gross_profit' => 'Gross profit',
                'expenses' => 'Expenses', 'net_profit' => 'Estimated net profit', 'tax' => 'Tax collected',
                'cash_in' => 'Cash in', 'cash_out' => 'Cash out', 'net_cash' => 'Net cash flow'] as $k => $label) {
                fputcsv($out, [$label, $k === 'orders' ? $s[$k] : $fmt($s[$k])]);
            }
            fputcsv($out, []);
            fputcsv($out, ['Date', 'Revenue', 'Expenses']);
            foreach ($series as $d) {
                fputcsv($out, [$d['date'], $fmt($d['revenue']), $fmt($d['expenses'])]);
            }
            fputcsv($out, []);
            fputcsv($out, ['Product', 'Quantity', 'Revenue', 'Gross profit']);
            foreach ($top as $p) {
                fputcsv($out, [$p['name_en'], $p['qty'], $fmt($p['revenue']), $fmt($p['profit'])]);
            }
            fclose($out);
        }, $name, ['Content-Type' => 'text/csv; charset=UTF-8']);
    }
}
