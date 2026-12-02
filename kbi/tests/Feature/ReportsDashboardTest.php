<?php

namespace Tests\Feature;

use App\Livewire\Portal\Reports;
use App\Services\CashSessionService;
use App\Services\ExpenseService;
use App\Services\PaymentService;
use App\Services\ReportService;
use App\Support\CurrentBusiness;
use Livewire\Livewire;
use Tests\TestCase;

class ReportsDashboardTest extends TestCase
{
    public function test_reports_dashboard_renders_all_sections_filters_charts_and_exports(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $branch = $b->branches()->firstOrFail();

        // Open a real cash session with $100.00 float
        app(CashSessionService::class)->open($b, $branch, 10000, $owner);

        // Record a real product sale ($20.00 revenue, $8.00 COGS -> $12.00 gross profit, 60.0% gross margin)
        $variant = $this->product($b, $owner, '10.00', '4.00', 10);
        $order = $this->posSale($b, $owner, [['variant_id' => $variant->id, 'quantity' => 2]]);
        app(PaymentService::class)->record($order, 'cash', 2000, 'USD', $owner);

        // Record a real cash-drawer expense ($5.00 -> net profit $7.00, 35.0% net margin, $5.00 cash withdrawal)
        app(CurrentBusiness::class)->runAs($b, function () use ($b, $owner) {
            app(ExpenseService::class)->record($b, [
                'amount' => '5.00',
                'currency' => 'USD',
                'spent_on' => now()->toDateString(),
                'description' => 'Ice and cups',
                'paid_from_cash_drawer' => true,
            ], $owner);
        });

        // Verify ReportService cash flow & yearly series directly
        [$from, $to] = ReportService::period('this_year');
        $reports = app(ReportService::class);
        $cf = $reports->cashFlowReport($b, $from, $to);
        $this->assertSame(10000, $cf['opening_balance']);
        $this->assertSame(2000, $cf['cash_inflow']);
        $this->assertSame(500, $cf['cash_outflow']);
        $this->assertSame(500, $cf['cash_withdrawals']);
        $this->assertSame(11500, $cf['closing_balance']);

        $yearly = $reports->trendSeries($b, $from, $to, 'yearly');
        $this->assertNotEmpty($yearly);
        $this->assertSame(2000, end($yearly)['revenue']);
        $this->assertSame(500, end($yearly)['expenses']);

        $this->clearTenant();
        $this->actingAs($owner);

        // Render main page and check key sections & real computed values
        $this->get(route('app.reports'))
            ->assertOk()
            ->assertSee('Analytics &amp; Reports', false)
            ->assertSee('Net Revenue')
            ->assertSee('Gross Profit')
            ->assertSee('Total Expenses')
            ->assertSee('Total Orders')
            ->assertSee('Revenue &amp; Expenses Analytics', false)
            ->assertSee('Profit &amp; Loss Report', false)
            ->assertSee('Cash Flow Report')
            ->assertSee('Sales Performance')
            ->assertSee('Recent Transactions')
            ->assertSee('$20.00')
            ->assertSee('$12.00')
            ->assertSee('$5.00')
            ->assertSee('$7.00')
            ->assertSee('60.0%')
            ->assertSee('35.0%')
            ->assertSee($order->displayNumber());

        // Test Livewire interactions: periods, granularities, chart types, rankings, tx filters & sorting
        app(CurrentBusiness::class)->set($b, $owner->memberships()->where('business_id', $b->id)->first());
        Livewire::actingAs($owner)
            ->test(Reports::class)
            ->set('period', 'today')
            ->assertOk()
            ->set('period', 'yesterday')
            ->assertOk()
            ->set('period', 'this_week')
            ->assertOk()
            ->set('period', 'last_month')
            ->assertOk()
            ->set('period', 'this_year')
            ->assertOk()
            ->call('setGranularity', 'weekly')
            ->call('setGranularity', 'monthly')
            ->call('setGranularity', 'yearly')
            ->call('setChartType', 'line')
            ->call('setChartType', 'bar')
            ->call('setRank', 'quantity')
            ->call('setRank', 'profit')
            ->set('txSearch', (string) $order->number)
            ->assertSee($order->displayNumber())
            ->set('txMethod', 'cash')
            ->set('txStatus', 'completed')
            ->call('sortTransactions', 'total_minor')
            ->call('resetTransactionFilters')
            ->assertSet('txSearch', '')
            ->assertSet('txStatus', 'all');

        // Test all export formats & scopes (CSV + Excel, Full + Financial + Sales)
        $this->clearTenant();
        $this->actingAs($owner);

        foreach (['csv', 'excel'] as $fmt) {
            foreach (['full', 'financial', 'sales'] as $scope) {
                $res = $this->get(route('app.reports.export', [
                    'period' => 'this_year',
                    'format' => $fmt,
                    'scope' => $scope,
                ]));
                $res->assertOk();
                $content = $res->streamedContent();
                $this->assertNotEmpty($content);
                if ($scope !== 'sales') {
                    $this->assertStringContainsString('Cash Flow', $content);
                }
                if ($scope !== 'financial') {
                    $this->assertStringContainsString('Sales Performance', $content);
                }
            }
        }
    }

    public function test_reports_dashboard_handles_empty_business_gracefully(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $this->clearTenant();
        $this->actingAs($owner);

        $this->get(route('app.reports', ['period' => 'this_month']))
            ->assertOk()
            ->assertSee('No revenue or expense activity recorded for this period.')
            ->assertSee('No product sales recorded in this period.')
            ->assertSee('No transactions recorded for this period.');
    }
}
