<?php

namespace App\Services;

use App\Enums\OrderStatus;
use App\Models\CashSession;
use App\Models\Order;
use App\Models\Refund;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * Refunds reduce revenue in the period they are issued. A full refund with
 * restock returns the goods and reverses their cost; a partial refund keeps
 * COGS because the goods were consumed.
 */
class RefundService
{
    public function __construct(private InventoryService $inventory, private LedgerService $ledger, private AuditLogger $audit) {}

    public function refund(Order $order, int $amountMinor, string $reason, bool $restock, User $by, string $method = 'cash'): Refund
    {
        $reason = trim($reason);
        if ($reason === '') {
            throw ValidationException::withMessages(['reason' => __('Please give a reason for the refund.')]);
        }

        return DB::transaction(function () use ($order, $amountMinor, $reason, $restock, $by, $method) {
            $order = Order::withoutGlobalScopes()->whereKey($order->id)->lockForUpdate()->firstOrFail();
            if ($order->status !== OrderStatus::Completed) {
                throw ValidationException::withMessages(['order' => __('Only completed orders can be refunded.')]);
            }
            $refundable = $order->paid_minor - $order->refunded_minor;
            if ($amountMinor <= 0 || $amountMinor > $refundable) {
                throw ValidationException::withMessages(['amount' => __('You can refund up to :amount.', ['amount' => money($refundable, $order->currency)])]);
            }
            $isFull = $amountMinor === $order->total_minor - $order->refunded_minor;
            $doRestock = $restock && $isFull;
            $costReversed = 0;
            if ($doRestock) {
                $this->inventory->reverseForOrder($order, 'refund');
                $costReversed = $order->cost_total_minor;
            }

            $r = new Refund([
                'order_id' => $order->id,
                'amount_minor' => $amountMinor,
                'cost_reversed_minor' => $costReversed,
                'method' => $method,
                'reason' => mb_substr($reason, 0, 250),
                'restocked' => $doRestock,
                'user_id' => $by->id,
                'cash_session_id' => $method === 'cash' ? CashSession::withoutGlobalScopes()->where('business_id', $order->business_id)
                    ->when($order->branch_id, fn ($q) => $q->where('branch_id', $order->branch_id))->whereNull('closed_at')->value('id') : null,
            ]);
            $r->business_id = $order->business_id;
            $r->save();

            $order->refunded_minor += $amountMinor;
            $order->payment_status = PaymentService::statusFor($order);
            $order->save();

            $this->ledger->record($order->business_id, 'out', 'refund', $amountMinor, $r, $method, $order->branch_id);
            $this->audit->business('order.refunded', $order, ['amount' => $amountMinor, 'restocked' => $doRestock], $order->business_id);

            return $r;
        });
    }
}
