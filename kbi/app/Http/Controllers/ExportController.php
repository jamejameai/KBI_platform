<?php

namespace App\Http\Controllers;

use App\Models\Expense;
use App\Services\ProductService;
use App\Services\ReportService;
use App\Support\CurrentBusiness;
use App\Support\Money;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\StreamedResponse;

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

    public function report(Request $request, ReportService $reports): StreamedResponse
    {
        $ctx = app(CurrentBusiness::class);
        $b = $ctx->get();
        $membership = $ctx->membership();
        abort_unless($membership && $membership->can('reports.export'), 403);

        $data = $request->validate([
            'period' => ['nullable', 'in:today,yesterday,this_week,last_7_days,last_30_days,last_90_days,this_month,last_month,this_year,custom'],
            'from' => ['nullable', 'date'],
            'to' => ['nullable', 'date'],
            'format' => ['nullable', 'in:csv,excel'],
            'scope' => ['nullable', 'in:full,financial,sales'],
        ]);

        $periodKey = $data['period'] ?? 'this_month';
        $format = $data['format'] ?? 'csv';
        $scope = $data['scope'] ?? 'full';

        [$from, $to] = ReportService::period($periodKey, $data['from'] ?? null, $data['to'] ?? null);
        $branchIds = $membership->branchIds();

        $summary = $reports->summary($b, $from, $to, $branchIds);
        $cashFlow = $reports->cashFlowReport($b, $from, $to, $branchIds);
        $daily = $reports->dailySeries($b, $from, $to, $branchIds);
        $topProducts = $reports->topProducts($b, $from, $to, 'revenue', 25, $branchIds);
        $methods = $reports->paymentMethods($b, $from, $to, $branchIds);
        $expenseCats = Expense::withoutGlobalScopes()
            ->where('expenses.business_id', $b->id)
            ->whereNull('expenses.voided_at')
            ->whereBetween('expenses.spent_on', [$from->toDateString(), $to->toDateString()])
            ->when($branchIds, fn ($q) => $q->where(fn ($q) => $q->whereIn('expenses.branch_id', $branchIds)->orWhereNull('expenses.branch_id')))
            ->leftJoin('expense_categories', 'expense_categories.id', '=', 'expenses.expense_category_id')
            ->groupBy('expense_categories.name_en', 'expense_categories.name_km')
            ->selectRaw('expense_categories.name_en, expense_categories.name_km, SUM(expenses.base_amount_minor) as total')
            ->orderByDesc('total')
            ->get()
            ->map(function ($cat) {
                $cat->name = app()->getLocale() === 'km' && $cat->name_km
                    ? $cat->name_km
                    : ($cat->name_en ?: 'Uncategorized');

                return $cat;
            });

        $cur = $b->base_currency;
        $fmt = fn (int $m) => Money::format($m, $cur);
        $grossMargin = $summary['net_revenue'] > 0 ? round(($summary['gross_profit'] / $summary['net_revenue']) * 100, 1) : 0.0;
        $netMargin = $summary['net_revenue'] > 0 ? round(($summary['net_profit'] / $summary['net_revenue']) * 100, 1) : 0.0;

        $slug = preg_replace('/[^a-z0-9-]+/i', '-', strtolower($b->slug));
        $scopeTag = $scope === 'full' ? 'report' : $scope.'-report';
        $ext = $format === 'excel' ? 'xls' : 'csv';
        $filename = "{$slug}-{$scopeTag}-{$from->toDateString()}-{$to->toDateString()}.{$ext}";

        if ($format === 'excel') {
            return $this->streamExcel(
                $filename,
                $b->name,
                $cur,
                $from->toDateString(),
                $to->toDateString(),
                $scope,
                $summary,
                $cashFlow,
                $grossMargin,
                $netMargin,
                $daily,
                $topProducts,
                $methods,
                $expenseCats,
                $fmt
            );
        }

        return response()->streamDownload(function () use (
            $b, $cur, $from, $to, $scope, $summary, $cashFlow, $grossMargin, $netMargin, $daily, $topProducts, $methods, $expenseCats, $fmt
        ) {
            $out = fopen('php://output', 'w');
            fwrite($out, "\xEF\xBB\xBF");

            fputcsv($out, ['Business', $b->name]);
            fputcsv($out, ['Report Scope', ucfirst($scope)]);
            fputcsv($out, ['Period', $from->toDateString().' to '.$to->toDateString()]);
            fputcsv($out, ['Currency', $cur]);
            fputcsv($out, ['Generated', now()->toDateTimeString()]);
            fputcsv($out, []);

            if (in_array($scope, ['full', 'financial'], true)) {
                fputcsv($out, ['Profit & Loss Summary', 'Amount']);
                fputcsv($out, ['Completed orders', $summary['orders']]);
                fputcsv($out, ['Gross sales (incl. tax)', $fmt($summary['gross_sales'])]);
                fputcsv($out, ['Discounts', $fmt($summary['discounts'])]);
                fputcsv($out, ['Tax', $fmt($summary['tax'])]);
                fputcsv($out, ['Total Revenue (excl. tax)', $fmt($summary['revenue'])]);
                fputcsv($out, ['Refunds', $fmt($summary['refunds'])]);
                fputcsv($out, ['Net Revenue', $fmt($summary['net_revenue'])]);
                fputcsv($out, ['Cost of Goods Sold (COGS)', $fmt($summary['cogs'])]);
                fputcsv($out, ['Gross Profit', $fmt($summary['gross_profit'])]);
                fputcsv($out, ['Gross Profit Margin', $grossMargin.'%']);
                fputcsv($out, ['Operating Expenses', $fmt($summary['expenses'])]);
                fputcsv($out, ['Net Profit / Net Loss (estimate)', $fmt($summary['net_profit'])]);
                fputcsv($out, ['Net Profit Margin', $netMargin.'%']);
                fputcsv($out, []);

                fputcsv($out, ['Cash Flow Summary', 'Amount']);
                fputcsv($out, ['Opening Cash Balance', $fmt($cashFlow['opening_balance'])]);
                fputcsv($out, ['Cash Inflow', $fmt($cashFlow['cash_inflow'])]);
                fputcsv($out, ['Cash Outflow', $fmt($cashFlow['cash_outflow'])]);
                fputcsv($out, ['Cash Withdrawals (Drawer Payouts)', $fmt($cashFlow['cash_withdrawals'])]);
                fputcsv($out, ['Closing Cash Balance', $fmt($cashFlow['closing_balance'])]);
                fputcsv($out, []);

                if ($expenseCats->isNotEmpty()) {
                    fputcsv($out, ['Expense Category', 'Total']);
                    foreach ($expenseCats as $cat) {
                        fputcsv($out, [$cat->name, $fmt((int) $cat->total)]);
                    }
                    fputcsv($out, []);
                }
            }

            if (in_array($scope, ['full', 'sales'], true)) {
                fputcsv($out, ['Sales Performance Summary', 'Value']);
                fputcsv($out, ['Total Sales (Net Revenue)', $fmt($summary['net_revenue'])]);
                fputcsv($out, ['Total Orders', $summary['orders']]);
                fputcsv($out, ['Average Order Value', $fmt($summary['avg_order'])]);
                fputcsv($out, []);

                fputcsv($out, ['Date', 'Revenue', 'Expenses', 'Gross Profit', 'Orders']);
                foreach ($daily as $d) {
                    fputcsv($out, [$d['date'], $fmt($d['revenue']), $fmt($d['expenses']), $fmt($d['gross_profit']), $d['orders']]);
                }
                fputcsv($out, []);

                fputcsv($out, ['Top Products', 'Units Sold', 'Revenue', 'Profit']);
                foreach ($topProducts as $p) {
                    fputcsv($out, [$p['name_en'], $p['qty'], $fmt($p['revenue']), $fmt($p['profit'])]);
                }
                fputcsv($out, []);

                if (! empty($methods)) {
                    fputcsv($out, ['Payment Method', 'Transactions', 'Total']);
                    foreach ($methods as $m) {
                        fputcsv($out, [strtoupper($m['method']), $m['count'], $fmt($m['total'])]);
                    }
                }
            }

            fclose($out);
        }, $filename, ['Content-Type' => 'text/csv; charset=UTF-8']);
    }

    private function streamExcel(
        string $filename,
        string $businessName,
        string $cur,
        string $fromStr,
        string $toStr,
        string $scope,
        array $summary,
        array $cashFlow,
        float $grossMargin,
        float $netMargin,
        array $daily,
        array $topProducts,
        array $methods,
        $expenseCats,
        callable $fmt
    ): StreamedResponse {
        return response()->streamDownload(function () use (
            $businessName, $cur, $fromStr, $toStr, $scope, $summary, $cashFlow, $grossMargin, $netMargin, $daily, $topProducts, $methods, $expenseCats, $fmt
        ) {
            $e = fn ($v) => htmlspecialchars((string) $v, ENT_QUOTES, 'UTF-8');
            echo "\xEF\xBB\xBF";
            echo '<html xmlns:o="urn:schemas-microsoft-com:office:office" xmlns:x="urn:schemas-microsoft-com:office:excel" xmlns="http://www.w3.org/TR/REC-html40">';
            echo '<head><meta http-equiv="Content-Type" content="text/html; charset=UTF-8"><style>';
            echo 'body{font-family:Calibri,Arial,sans-serif;color:#252B27;font-size:11pt;}';
            echo 'h2{color:#176B43;margin:0 0 4px 0;} h3{color:#252B27;margin:18px 0 6px 0;}';
            echo 'table{border-collapse:collapse;width:100%;margin-bottom:14px;}';
            echo 'th{background:#F8FAF9;color:#252B27;font-weight:bold;border:1px solid #E7EBE8;padding:6px 10px;text-align:left;}';
            echo 'td{border:1px solid #E7EBE8;padding:6px 10px;} .num{text-align:right;} .total{font-weight:bold;background:#F8FAF9;color:#176B43;}';
            echo '</style></head><body>';
            echo '<h2>'.$e($businessName).' — Analytics &amp; Reports ('.$e(ucfirst($scope)).')</h2>';
            echo '<p>Period: '.$e($fromStr).' to '.$e($toStr).' | Currency: '.$e($cur).' | Generated: '.$e(now()->toDateTimeString()).'</p>';

            if (in_array($scope, ['full', 'financial'], true)) {
                echo '<h3>Profit &amp; Loss Report</h3><table><tr><th>Line Item</th><th class="num">Amount</th></tr>';
                $plRows = [
                    ['Total Revenue', $fmt($summary['revenue'])],
                    ['Refunds', $fmt($summary['refunds'])],
                    ['Net Revenue', $fmt($summary['net_revenue'])],
                    ['Cost of Goods Sold', $fmt($summary['cogs'])],
                    ['Gross Profit', $fmt($summary['gross_profit'])],
                    ['Gross Profit Margin', $grossMargin.'%'],
                    ['Operating Expenses', $fmt($summary['expenses'])],
                ];
                foreach ($plRows as [$label, $val]) {
                    echo '<tr><td>'.$e($label).'</td><td class="num">'.$e($val).'</td></tr>';
                }
                echo '<tr class="total"><td>Net Profit / Net Loss (Estimate)</td><td class="num">'.$e($fmt($summary['net_profit'])).'</td></tr>';
                echo '<tr><td>Net Profit Margin</td><td class="num">'.$e($netMargin.'%').'</td></tr></table>';

                echo '<h3>Cash Flow Report</h3><table><tr><th>Cash Flow Item</th><th class="num">Amount</th></tr>';
                echo '<tr><td>Opening Cash Balance</td><td class="num">'.$e($fmt($cashFlow['opening_balance'])).'</td></tr>';
                echo '<tr><td>Cash Inflow</td><td class="num">'.$e($fmt($cashFlow['cash_inflow'])).'</td></tr>';
                echo '<tr><td>Cash Outflow</td><td class="num">'.$e($fmt($cashFlow['cash_outflow'])).'</td></tr>';
                echo '<tr><td>Cash Withdrawals (Drawer Payouts)</td><td class="num">'.$e($fmt($cashFlow['cash_withdrawals'])).'</td></tr>';
                echo '<tr class="total"><td>Closing Cash Balance</td><td class="num">'.$e($fmt($cashFlow['closing_balance'])).'</td></tr></table>';

                if ($expenseCats->isNotEmpty()) {
                    echo '<h3>Expenses by Category</h3><table><tr><th>Category</th><th class="num">Total</th></tr>';
                    foreach ($expenseCats as $cat) {
                        echo '<tr><td>'.$e($cat->name).'</td><td class="num">'.$e($fmt((int) $cat->total)).'</td></tr>';
                    }
                    echo '</table>';
                }
            }

            if (in_array($scope, ['full', 'sales'], true)) {
                echo '<h3>Sales Performance</h3><table><tr><th>Metric</th><th class="num">Value</th></tr>';
                echo '<tr><td>Total Sales (Net Revenue)</td><td class="num">'.$e($fmt($summary['net_revenue'])).'</td></tr>';
                echo '<tr><td>Total Orders</td><td class="num">'.$e((string) $summary['orders']).'</td></tr>';
                echo '<tr><td>Average Order Value</td><td class="num">'.$e($fmt($summary['avg_order'])).'</td></tr></table>';

                echo '<h3>Product Sales Ranking</h3><table><tr><th>Product</th><th class="num">Units Sold</th><th class="num">Revenue</th><th class="num">Profit</th></tr>';
                foreach ($topProducts as $p) {
                    echo '<tr><td>'.$e($p['name_en']).'</td><td class="num">'.$e((string) $p['qty']).'</td><td class="num">'.$e($fmt($p['revenue'])).'</td><td class="num">'.$e($fmt($p['profit'])).'</td></tr>';
                }
                echo '</table>';

                echo '<h3>Daily Sales &amp; Expenses Trend</h3><table><tr><th>Date</th><th class="num">Revenue</th><th class="num">Expenses</th><th class="num">Orders</th></tr>';
                foreach ($daily as $d) {
                    echo '<tr><td>'.$e($d['date']).'</td><td class="num">'.$e($fmt($d['revenue'])).'</td><td class="num">'.$e($fmt($d['expenses'])).'</td><td class="num">'.$e((string) $d['orders']).'</td></tr>';
                }
                echo '</table>';

                if (! empty($methods)) {
                    echo '<h3>Payment Methods</h3><table><tr><th>Method</th><th class="num">Transactions</th><th class="num">Total</th></tr>';
                    foreach ($methods as $m) {
                        echo '<tr><td>'.$e(strtoupper($m['method'])).'</td><td class="num">'.$e((string) $m['count']).'</td><td class="num">'.$e($fmt($m['total'])).'</td></tr>';
                    }
                    echo '</table>';
                }
            }

            echo '</body></html>';
        }, $filename, ['Content-Type' => 'application/vnd.ms-excel; charset=UTF-8']);
    }
}
