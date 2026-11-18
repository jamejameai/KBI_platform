<?php

namespace App\Services;

use App\Models\Business;
use App\Models\Plan;
use App\Models\Subscription;
use App\Models\SubscriptionInvoice;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * Platform-side subscription management. Expiry never deletes data: an
 * expired business keeps read/export access under the default plan's limits.
 */
class SubscriptionService
{
    public function __construct(private AuditLogger $audit, private EntitlementService $entitlements) {}

    public function assign(Business $b, Plan $plan, string $status, ?int $months, User $by): Subscription
    {
        if (! in_array($status, ['trialing', 'active', 'past_due'], true)) {
            throw ValidationException::withMessages(['status' => 'Invalid status']);
        }

        return DB::transaction(function () use ($b, $plan, $status, $months, $by) {
            Subscription::query()->where('business_id', $b->id)->whereIn('status', ['trialing', 'active', 'past_due'])
                ->update(['status' => 'cancelled', 'cancelled_at' => now()]);
            $sub = new Subscription(['plan_id' => $plan->id, 'status' => $status]);
            $sub->business_id = $b->id;
            if ($status === 'trialing') {
                $sub->trial_ends_at = now()->addDays(max(1, $plan->trial_days ?: 14));
            } elseif ($status === 'active') {
                $sub->current_period_start = now();
                $sub->current_period_end = $plan->price_minor > 0 ? now()->addMonths($months ?: $plan->billing_period_months) : null;
            }
            $sub->save();
            if ($status === 'active' && $plan->price_minor > 0) {
                $this->invoice($sub, $plan, 'pending');
            }
            $this->entitlements->flush();
            $this->audit->platform('subscription.assigned', $sub, ['plan' => $plan->slug, 'status' => $status, 'by' => $by->id], $b->id);

            return $sub;
        });
    }

    public function invoice(Subscription $sub, Plan $plan, string $status = 'pending'): SubscriptionInvoice
    {
        return SubscriptionInvoice::create([
            'subscription_id' => $sub->id, 'business_id' => $sub->business_id, 'plan_id' => $plan->id,
            'amount_minor' => $plan->price_minor, // price is per billing period
            'currency' => $plan->currency,
            'period_start' => ($sub->current_period_start ?? now())->toDateString(),
            'period_end' => ($sub->current_period_end ?? now()->addMonths($plan->billing_period_months))->toDateString(),
            'status' => $status,
        ]);
    }

    /** Admin records a payment received outside the platform (cash, bank). */
    public function markInvoicePaid(SubscriptionInvoice $inv, string $reference, User $by): void
    {
        if ($inv->status !== 'pending') {
            throw ValidationException::withMessages(['invoice' => 'Invoice is not pending.']);
        }
        if (trim($reference) === '') {
            throw ValidationException::withMessages(['reference' => 'A payment reference is required.']);
        }
        $inv->forceFill(['status' => 'paid', 'paid_at' => now(), 'payment_reference' => trim($reference), 'recorded_by' => $by->id])->save();
        $this->audit->platform('subscription.invoice_paid', $inv, ['reference' => $reference], $inv->business_id);
    }

    /** Scheduled: lapse trials and paid periods that ended. */
    public function expireLapsed(): int
    {
        $n = Subscription::query()->where('status', 'trialing')->where('trial_ends_at', '<', now())->update(['status' => 'expired']);
        $n += Subscription::query()->where('status', 'active')->whereNotNull('current_period_end')
            ->where('current_period_end', '<', now())->update(['status' => 'expired']);

        return $n;
    }
}
