<?php

namespace App\Services;

use App\Models\CashSession;
use App\Models\Order;
use App\Models\Payment;
use App\Models\User;
use App\Support\Money;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * Records payments against orders.
 *
 *  - cash / card: confirmed by the staff member who received them.
 *  - bank_transfer: requires a transfer reference typed by staff.
 *  - khqr / aba_payway: created PENDING. They become verified only through
 *    a provider webhook (when a gateway is configured) or an authorised
 *    manual reconciliation with a bank reference. Showing a QR code never
 *    marks anything as paid.
 */
class PaymentService
{
    public const STAFF_CONFIRMED = ['cash', 'card'];

    public const NEEDS_REFERENCE = ['bank_transfer'];

    public const DIGITAL = ['khqr', 'aba_payway'];

    public function __construct(private LedgerService $ledger, private AuditLogger $audit) {}

    public function record(Order $order, string $method, int $tenderedMinor, string $currency, User $by, ?string $reference = null): Payment
    {
        $b = $order->business;
        if (! in_array($method, $b->enabledPaymentMethods(), true) && $method !== 'cash') {
            throw ValidationException::withMessages(['method' => __('This payment method is not enabled.')]);
        }
        if (! array_key_exists($currency, config('kbi.currencies'))) {
            throw ValidationException::withMessages(['currency' => __('Unsupported currency.')]);
        }
        if ($tenderedMinor <= 0) {
            throw ValidationException::withMessages(['amount' => __('Enter an amount greater than zero.')]);
        }
        if (in_array($order->status->value, ['cancelled', 'rejected'], true)) {
            throw ValidationException::withMessages(['order' => __('Cancelled orders cannot be paid.')]);
        }
        $reference = $reference !== null ? trim($reference) : null;
        if (in_array($method, self::NEEDS_REFERENCE, true) && ! $reference) {
            throw ValidationException::withMessages(['reference' => __('Enter the transfer reference.')]);
        }

        return DB::transaction(function () use ($order, $b, $method, $tenderedMinor, $currency, $by, $reference) {
            $order = Order::withoutGlobalScopes()->whereKey($order->id)->lockForUpdate()->firstOrFail();
            $pending = (int) $order->payments()->where('status', 'pending')->sum('amount_minor');
            $balance = $order->total_minor - $order->paid_minor - $pending;
            if ($balance <= 0) {
                throw ValidationException::withMessages(['amount' => __('This order is already fully paid.')]);
            }
            $rate = $b->currentRate();
            $base = Money::convert($tenderedMinor, $currency, $b->base_currency, $rate);
            // Cash handed over beyond the balance is change, not revenue.
            $applied = min($base, $balance);

            $verifiedNow = in_array($method, self::STAFF_CONFIRMED, true) || in_array($method, self::NEEDS_REFERENCE, true);
            $p = new Payment([
                'order_id' => $order->id,
                'method' => $method,
                'status' => $verifiedNow ? 'verified' : 'pending',
                'currency' => $currency,
                'tendered_minor' => $tenderedMinor,
                'amount_minor' => $applied,
                'exchange_rate' => $rate,
                'provider' => in_array($method, self::DIGITAL, true) ? $method : (in_array($method, self::NEEDS_REFERENCE, true) ? 'bank' : null),
                'provider_reference' => $reference ?: null,
                'verification' => $verifiedNow ? ($method === 'bank_transfer' ? 'manual_review' : 'staff_cash') : null,
                'received_by' => $by->id,
                'verified_by' => $verifiedNow ? $by->id : null,
                'verified_at' => $verifiedNow ? now() : null,
                'cash_session_id' => $method === 'cash' ? $this->openSessionId($order) : null,
            ]);
            $p->business_id = $b->id;
            $p->save();

            if ($verifiedNow) {
                $this->applyVerified($order, $p);
            }

            return $p;
        });
    }

    /** Authorised manual reconciliation of a pending digital payment. */
    public function verifyManually(Payment $payment, User $by, string $reference): Payment
    {
        $reference = trim($reference);
        if ($reference === '') {
            throw ValidationException::withMessages(['reference' => __('Enter the bank or KHQR transaction reference.')]);
        }

        return DB::transaction(function () use ($payment, $by, $reference) {
            $payment = Payment::withoutGlobalScopes()->whereKey($payment->id)->lockForUpdate()->firstOrFail();
            if ($payment->status !== 'pending') {
                throw ValidationException::withMessages(['payment' => __('This payment is not pending.')]);
            }
            if (Payment::withoutGlobalScopes()->where('provider', $payment->provider)->where('provider_reference', $reference)->exists()) {
                throw ValidationException::withMessages(['reference' => __('This reference has already been used for another payment.')]);
            }
            $payment->forceFill(['status' => 'verified', 'verification' => 'manual_review', 'provider_reference' => $reference,
                'verified_by' => $by->id, 'verified_at' => now()])->save();
            $order = Order::withoutGlobalScopes()->whereKey($payment->order_id)->lockForUpdate()->firstOrFail();
            $this->applyVerified($order, $payment);
            $this->audit->business('payment.verified_manually', $payment, ['reference' => $reference], $payment->business_id);

            return $payment;
        });
    }

    public function markFailed(Payment $payment, User $by): void
    {
        if ($payment->status !== 'pending') {
            throw ValidationException::withMessages(['payment' => __('This payment is not pending.')]);
        }
        $payment->forceFill(['status' => 'failed', 'verified_by' => $by->id])->save();
        $this->audit->business('payment.marked_failed', $payment, [], $payment->business_id);
    }

    private function applyVerified(Order $order, Payment $p): void
    {
        $order->paid_minor = min($order->total_minor, $order->paid_minor + $p->amount_minor);
        $order->payment_status = self::statusFor($order);
        $order->save();
        $this->ledger->record($order->business_id, 'in', 'order_payment', $p->amount_minor, $p, $p->method, $order->branch_id);
    }

    public static function statusFor(Order $order): string
    {
        if ($order->refunded_minor > 0) {
            return $order->refunded_minor >= $order->paid_minor ? 'refunded' : 'partially_refunded';
        }
        if ($order->paid_minor >= $order->total_minor) {
            return 'paid';
        }
        if ($order->payment_status === 'credit') {
            return 'credit';
        }

        return $order->paid_minor > 0 ? 'partially_paid' : 'unpaid';
    }

    private function openSessionId(Order $order): ?int
    {
        return CashSession::withoutGlobalScopes()->where('business_id', $order->business_id)
            ->when($order->branch_id, fn ($q) => $q->where('branch_id', $order->branch_id))
            ->whereNull('closed_at')->latest('id')->value('id');
    }
}
