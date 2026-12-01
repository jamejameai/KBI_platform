<?php

namespace Tests\Feature;

use App\Models\FinancialTransaction;
use App\Models\Payment;
use App\Models\StockLevel;
use App\Services\CashSessionService;
use App\Services\DebtService;
use App\Services\ExchangeRateService;
use App\Services\ExpenseService;
use App\Services\PaymentService;
use App\Services\RefundService;
use App\Services\ReportService;
use App\Support\CurrentBusiness;
use App\Support\Money;
use Illuminate\Validation\ValidationException;
use Tests\TestCase;

/** Scenario 5 and the "no double counting" rules. */
class FinanceTest extends TestCase
{
    private function summary($b): array
    {
        [$f, $t] = ReportService::period('today');

        return app(ReportService::class)->summary($b, $f, $t);
    }

    public function test_sale_expense_and_profit_are_computed_from_records(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, '5.00', '2.00');
        $o = $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 2]]);
        app(PaymentService::class)->record($o, 'cash', 1000, 'USD', $owner);
        app(CurrentBusiness::class)->runAs($b, fn () => app(ExpenseService::class)->record($b,
            ['amount' => '1.50', 'currency' => 'USD', 'spent_on' => now()->toDateString()], $owner));

        $s = $this->summary($b);
        $this->assertSame(1000, $s['revenue']);
        $this->assertSame(400, $s['cogs']);
        $this->assertSame(600, $s['gross_profit']);
        $this->assertSame(150, $s['expenses']);
        $this->assertSame(450, $s['net_profit']);
        $this->assertSame(1000, $s['cash_in']);
        $this->assertFalse($s['cost_data_incomplete']);
    }

    public function test_debt_repayment_is_cash_in_but_never_new_revenue(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, '10.00', '4.00');
        $o = $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 1]]);
        $customer = $b->customers()->create(['name' => 'Dara']);
        $debt = app(DebtService::class)->createFromOrder($o, $customer, null, $owner);
        $this->assertSame('credit', $o->fresh()->payment_status);
        $before = $this->summary($b);

        app(DebtService::class)->recordPayment($debt, 400, 'USD', 'cash', $owner);
        app(DebtService::class)->recordPayment($debt->fresh(), 600, 'USD', 'cash', $owner);
        $after = $this->summary($b);

        $this->assertSame(1000, $before['revenue']);
        $this->assertSame($before['revenue'], $after['revenue'], 'Revenue unchanged by repayments');
        $this->assertSame(1000, $after['cash_in'] - $before['cash_in']);
        $this->assertSame('paid', $debt->fresh()->status);
        $this->assertSame('paid', $o->fresh()->payment_status);
        $this->assertSame(1000, $o->fresh()->paid_minor);
    }

    public function test_manual_debts_are_not_revenue_and_overpayment_is_rejected(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $c = $b->customers()->create(['name' => 'Pov']);
        $debt = app(DebtService::class)->createManual($b, $c, 500, null, 'Old balance', $owner);
        $this->assertSame(0, $this->summary($b)['revenue']);
        $this->expectException(ValidationException::class);
        app(DebtService::class)->recordPayment($debt, 501, 'USD', 'cash', $owner);
    }

    public function test_riel_payment_uses_and_records_the_business_rate(): void
    {
        [$b, $owner] = $this->makeBusiness();
        app(ExchangeRateService::class)->set($b, '4050', $owner);
        $v = $this->product($b, $owner, '2.00');
        $o = $this->posSale($b->fresh(), $owner, [['variant_id' => $v->id, 'quantity' => 1]]);
        $p = app(PaymentService::class)->record($o, 'cash', 8100, 'KHR', $owner);
        $this->assertSame(200, $p->amount_minor);
        $this->assertSame('4050', Money::normalizeRate($p->exchange_rate));
        $this->assertSame('paid', $o->fresh()->payment_status);

        // Changing the rate later never rewrites history.
        app(ExchangeRateService::class)->set($b, '4200', $owner);
        $this->assertSame('4050', Money::normalizeRate($p->fresh()->exchange_rate));
    }

    public function test_cash_overpayment_is_change_not_revenue(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, '3.25');
        $o = $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 1]]);
        $p = app(PaymentService::class)->record($o, 'cash', 500, 'USD', $owner);
        $this->assertSame(325, $p->amount_minor);
        $this->assertSame(500, $p->tendered_minor);
        $this->assertSame(325, (int) FinancialTransaction::withoutGlobalScopes()->where('business_id', $b->id)->sum('amount_minor'));
    }

    public function test_digital_payments_stay_pending_until_verified_with_a_unique_reference(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, '4.00');
        $o1 = $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 1]]);
        $o2 = $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 1]]);
        $pay = app(PaymentService::class);

        $p = $pay->record($o1, 'khqr', 400, 'USD', $owner);
        $this->assertSame('pending', $p->status);
        $this->assertSame('unpaid', $o1->fresh()->payment_status);
        $this->assertSame(0, (int) FinancialTransaction::withoutGlobalScopes()->where('business_id', $b->id)->sum('amount_minor'));

        $pay->verifyManually($p, $owner, 'BKG-778899');
        $this->assertSame('paid', $o1->fresh()->payment_status);

        $p2 = $pay->record($o2, 'khqr', 400, 'USD', $owner);
        $this->expectException(ValidationException::class);
        $pay->verifyManually($p2, $owner, 'BKG-778899'); // same bank reference cannot pay twice
    }

    public function test_payment_amounts_are_immutable(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner);
        $o = $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 1]]);
        $p = app(PaymentService::class)->record($o, 'cash', 200, 'USD', $owner);
        $this->expectException(\LogicException::class);
        Payment::withoutGlobalScopes()->find($p->id)->update(['amount_minor' => 1]);
    }

    public function test_full_refund_with_restock_reverses_cost_and_stock(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, '5.00', '2.00', stock: 10);
        $o = $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 2]]);
        app(PaymentService::class)->record($o, 'cash', 1000, 'USD', $owner);
        app(RefundService::class)->refund($o, 1000, 'Wrong order', true, $owner);

        $s = $this->summary($b);
        $this->assertSame(0, $s['net_revenue']);
        $this->assertSame(0, $s['cogs']);
        $this->assertSame(10, (int) StockLevel::withoutGlobalScopes()->where('product_variant_id', $v->id)->sum('quantity'));
        $this->assertSame('refunded', $o->fresh()->payment_status);
        $this->expectException(ValidationException::class);
        app(RefundService::class)->refund($o->fresh(), 1, 'again', false, $owner);
    }

    public function test_partial_refund_keeps_cost_of_goods(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, '5.00', '2.00');
        $o = $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 2]]);
        app(PaymentService::class)->record($o, 'cash', 1000, 'USD', $owner);
        app(RefundService::class)->refund($o, 300, 'Cold coffee', true, $owner);
        $s = $this->summary($b);
        $this->assertSame(700, $s['net_revenue']);
        $this->assertSame(400, $s['cogs']);
        $this->assertSame('partially_refunded', $o->fresh()->payment_status);
    }

    public function test_riel_expense_is_converted_and_voided_expenses_are_excluded(): void
    {
        [$b, $owner] = $this->makeBusiness();
        app(ExchangeRateService::class)->set($b, '4000', $owner);
        $e = app(CurrentBusiness::class)->runAs($b, fn () => app(ExpenseService::class)->record($b->fresh(),
            ['amount' => '40,000', 'currency' => 'KHR', 'spent_on' => now()->toDateString()], $owner));
        $this->assertSame(40000, $e->amount_minor);
        $this->assertSame(1000, $e->base_amount_minor);
        $this->assertSame(1000, $this->summary($b)['expenses']);
        app(ExpenseService::class)->void($e, 'Duplicate', $owner);
        $this->assertSame(0, $this->summary($b)['expenses']);
        $this->assertDatabaseHas('expenses', ['id' => $e->id]); // never deleted
    }

    public function test_cash_session_reconciles_expected_and_counted_cash(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $branch = $b->branches()->where('is_main', true)->first();
        $svc = app(CashSessionService::class);
        $s = $svc->open($b, $branch, 2000, $owner);
        $v = $this->product($b, $owner, '3.00');
        $o = $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 1]], ['branch_id' => $branch->id]);
        app(PaymentService::class)->record($o, 'cash', 300, 'USD', $owner);
        app(CurrentBusiness::class)->runAs($b, fn () => app(ExpenseService::class)->record($b,
            ['amount' => '1.00', 'currency' => 'USD', 'spent_on' => now()->toDateString(), 'paid_from_cash_drawer' => true, 'branch_id' => $branch->id], $owner));
        $this->assertSame(2200, $svc->expected($s));
        $closed = $svc->close($s, 2150, null, $owner);
        $this->assertSame(-50, $closed->difference_minor);
    }

    public function test_daily_series_matches_summary_revenue(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, '2.50');
        foreach (range(1, 3) as $i) {
            $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => $i]]);
        }
        [$f, $t] = ReportService::period('last_7_days');
        $series = app(ReportService::class)->dailySeries($b, $f, $t);
        $this->assertCount(7, $series);
        $this->assertSame(app(ReportService::class)->summary($b, $f, $t)['revenue'], array_sum(array_column($series, 'revenue')));
    }

    public function test_branch_comparison_with_multiple_branches(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $main = $b->branches()->where('is_main', true)->first();
        $river = $b->branches()->create(['name' => 'Riverside', 'is_active' => true]);
        $v = $this->product($b, $owner, '2.00', extra: ['track_stock' => false]);
        $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 3]], ['branch_id' => $main->id]);
        $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 1]], ['branch_id' => $river->id]);
        [$f, $t] = ReportService::period('today');
        $rows = collect(app(ReportService::class)->branchBreakdown($b, $f, $t))->pluck('revenue', 'branch')->all();
        $this->assertSame(['Main' => 600, 'Riverside' => 200], $rows);
        $this->clearTenant();
        $this->actingAs($owner)->get(route('app.dashboard'))->assertOk()->assertSee('Riverside');
        $this->get(route('app.reports'))->assertOk();
    }

    public function test_reports_flag_missing_cost_data(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, '5.00', '0');
        $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 1]]);
        $this->assertTrue($this->summary($b)['cost_data_incomplete']);
    }

    public function test_chart_series_adapts_granularity_and_channel_breakdown_matches_sales(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, '4.00', '1.50');
        $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 2]]);

        $reports = app(ReportService::class);

        [$fDay, $tDay] = ReportService::period('today');
        $hourly = $reports->chartSeries($b, $fDay, $tDay);
        $this->assertSame('hourly', $hourly['granularity']);
        $this->assertCount(24, $hourly['points']);
        $this->assertSame(800, array_sum(array_column($hourly['points'], 'revenue')));
        $this->assertSame(1, array_sum(array_column($hourly['points'], 'orders')));

        [$fWeek, $tWeek] = ReportService::period('last_7_days');
        $daily = $reports->chartSeries($b, $fWeek, $tWeek);
        $this->assertSame('daily', $daily['granularity']);
        $this->assertCount(7, $daily['points']);
        $this->assertSame(800, array_sum(array_column($daily['points'], 'revenue')));

        [$f90, $t90] = ReportService::period('last_90_days');
        $weekly = $reports->chartSeries($b, $f90, $t90);
        $this->assertSame('weekly', $weekly['granularity']);
        $this->assertSame(800, array_sum(array_column($weekly['points'], 'revenue')));

        [$fYear, $tYear] = [now()->subDays(220)->startOfDay(), now()->endOfDay()];
        $monthly = $reports->chartSeries($b, $fYear, $tYear);
        $this->assertSame('monthly', $monthly['granularity']);
        $this->assertSame(800, array_sum(array_column($monthly['points'], 'revenue')));

        $channels = $reports->channelBreakdown($b, $fDay, $tDay);
        $this->assertCount(1, $channels);
        $this->assertSame('pos', $channels[0]['channel']);
        $this->assertSame(800, $channels[0]['revenue']);

        [$pFrom, $pTo] = ReportService::previousPeriod($fWeek, $tWeek);
        $this->assertSame(7, (int) $pFrom->copy()->startOfDay()->diffInDays($pTo->copy()->startOfDay()) + 1);
        $this->assertTrue($pTo->lt($fWeek));
    }
}
