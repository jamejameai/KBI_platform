<?php

namespace App\Livewire\Admin;

use App\Livewire\Admin\Concerns\AdminComponent;
use App\Models\AuditLog;
use App\Models\Business;
use App\Models\Order;
use App\Models\Plan;
use App\Models\SubscriptionInvoice;
use App\Services\AuditLogger;
use App\Services\ReportService;
use App\Services\SubscriptionService;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Locked;
use Livewire\Component;

#[Layout('components.layouts.admin')]
class BusinessShow extends Component
{
    use AdminComponent;

    #[Locked]
    public int $businessId;

    public string $reason = '';

    public string $planId = '';

    public string $planStatus = 'active';

    public string $months = '1';

    public $payInvoice = null;

    public string $payRef = '';

    public bool $showFinance = false;

    public function mount(Business $business): void
    {
        $this->businessId = $business->id;
    }

    private function b(): Business
    {
        return Business::query()->findOrFail($this->businessId);
    }

    public function suspend(AuditLogger $audit): void
    {
        $this->validate(['reason' => ['required', 'string', 'max:250']]);
        $b = $this->b();
        $b->forceFill(['status' => 'suspended', 'suspended_reason' => $this->reason])->save();
        $audit->platform('business.suspended', $b, ['reason' => $this->reason], $b->id);
        $this->reason = '';
        $this->toast('Business suspended.');
    }

    public function activate(AuditLogger $audit): void
    {
        $b = $this->b();
        $b->forceFill(['status' => 'active', 'suspended_reason' => null])->save();
        $audit->platform('business.activated', $b, [], $b->id);
        $this->toast('Business activated.');
    }

    public function assignPlan(SubscriptionService $subs): void
    {
        $this->validate(['planId' => ['required', 'exists:plans,id'], 'planStatus' => ['required', 'in:trialing,active,past_due'], 'months' => ['required', 'integer', 'min:1', 'max:36']]);
        $subs->assign($this->b(), Plan::findOrFail($this->planId), $this->planStatus, (int) $this->months, auth()->user());
        $this->toast('Subscription updated.');
    }

    public function markPaid(SubscriptionService $subs): void
    {
        $this->validate(['payRef' => ['required', 'string', 'max:120']]);
        $inv = SubscriptionInvoice::where('business_id', $this->businessId)->findOrFail((int) $this->payInvoice);
        $subs->markInvoicePaid($inv, $this->payRef, auth()->user());
        $this->reset('payInvoice', 'payRef');
        $this->toast('Invoice marked as paid.');
    }

    /** Exceptional, owner-authorised, read-only access; every view is audited. */
    public function openFinance(AuditLogger $audit): void
    {
        $b = $this->b();
        abort_unless($b->supportAccessActive(), 403);
        $audit->platform('support.financial_summary_viewed', $b, ['until' => (string) $b->support_access_until], $b->id);
        $this->showFinance = true;
    }

    public function render(ReportService $reports)
    {
        $b = $this->b()->load(['type', 'owner', 'branches']);
        $finance = null;
        if ($this->showFinance && $b->supportAccessActive()) {
            [$f, $t] = ReportService::period('last_30_days');
            $finance = $reports->summary($b, $f, $t);
        }

        return view('livewire.admin.business-show', [
            'b' => $b,
            'members' => $b->memberships()->with('user')->get(),
            'counts' => ['products' => $b->products()->withoutGlobalScopes()->count(), 'orders' => Order::withoutGlobalScopes()->where('business_id', $b->id)->count(),
                'customers' => $b->customers()->withoutGlobalScopes()->count(), 'tables' => $b->tables()->withoutGlobalScopes()->count()],
            'subs' => $b->subscriptions()->with('plan')->latest('id')->get(),
            'invoices' => SubscriptionInvoice::where('business_id', $b->id)->with('plan')->latest()->get(),
            'plans' => Plan::orderBy('sort')->get(),
            'finance' => $finance,
            'audit' => AuditLog::query()->where('business_id', $b->id)->where('scope', 'platform')->with('user')->latest('id')->limit(20)->get(),
        ])->title($b->name);
    }
}
