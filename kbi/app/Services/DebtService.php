<?php

namespace App\Services;

use App\Models\Business;
use App\Models\CashSession;
use App\Models\Customer;
use App\Models\CustomerDebt;
use App\Models\DebtPayment;
use App\Models\Order;
use App\Models\User;
use App\Support\Money;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * Customer credit ("debt book").
 *
 * Revenue rule: a sale on credit is revenue once — when its order completes.
 * Collecting the debt later is a cash inflow only (ledger type debt_payment);
 * it is never counted as a new sale. Manual (opening-balance) debts are never
 * revenue at all.
 */
class DebtService
{
    public function __construct(private LedgerService $ledger, private AuditLogger $audit) {}

    public function createFromOrder(Order $order, Customer $customer, ?string $dueDate, User $by): CustomerDebt
    {
        if ((int) $customer->business_id !== (int) $order->business_id) {
            throw new \LogicException('Cross-tenant debt.');
        }

        return DB::transaction(function () use ($order, $customer, $dueDate, $by) {
            $order = Order::withoutGlobalScopes()->whereKey($order->id)->lockForUpdate()->firstOrFail();
            $balance = $order->total_minor - $order->paid_minor;
            if ($balance <= 0) {
                throw ValidationException::withMessages(['order' => __('Nothing left to put on credit.')]);
            }
            if (CustomerDebt::withoutGlobalScopes()->where('order_id', $order->id)->where('status', 'open')->exists()) {
                throw ValidationException::withMessages(['order' => __('This order is already on credit.')]);
            }
            $d = new CustomerDebt(['customer_id' => $customer->id, 'order_id' => $order->id, 'origin' => 'sale',
                'amount_minor' => $balance, 'due_date' => $dueDate, 'created_by' => $by->id,
                'note' => __('Order :n', ['n' => $order->displayNumber()])]);
            $d->business_id = $order->business_id;
            $d->save();
            $order->customer_id ??= $customer->id;
            $order->payment_status = 'credit';
            $order->save();
            $this->audit->business('debt.created_from_order', $d, ['amount' => $balance], $order->business_id);

            return $d;
        });
    }

    public function createManual(Business $b, Customer $customer, int $amountMinor, ?string $dueDate, ?string $note, User $by): CustomerDebt
    {
        if ($amountMinor <= 0) {
            throw ValidationException::withMessages(['amount' => __('Enter an amount greater than zero.')]);
        }
        if ((int) $customer->business_id !== $b->id) {
            throw new \LogicException('Cross-tenant debt.');
        }
        $d = new CustomerDebt(['customer_id' => $customer->id, 'origin' => 'manual', 'amount_minor' => $amountMinor,
            'due_date' => $dueDate, 'note' => $note, 'created_by' => $by->id]);
        $d->business_id = $b->id;
        $d->save();
        $this->audit->business('debt.created_manual', $d, ['amount' => $amountMinor], $b->id);

        return $d;
    }

    public function recordPayment(CustomerDebt $debt, int $tenderedMinor, string $currency, string $method, User $by, ?string $note = null): DebtPayment
    {
        if ($tenderedMinor <= 0) {
            throw ValidationException::withMessages(['amount' => __('Enter an amount greater than zero.')]);
        }

        return DB::transaction(function () use ($debt, $tenderedMinor, $currency, $method, $by, $note) {
            $debt = CustomerDebt::withoutGlobalScopes()->whereKey($debt->id)->lockForUpdate()->firstOrFail();
            if ($debt->status !== 'open') {
                throw ValidationException::withMessages(['amount' => __('This debt is already settled.')]);
            }
            $b = $debt->business;
            $rate = $b->currentRate();
            $base = Money::convert($tenderedMinor, $currency, $b->base_currency, $rate);
            $remaining = $debt->remainingMinor();
            // Allow one minor unit of rounding only when converting between currencies.
            $tolerance = $currency === $b->base_currency ? 0 : 1;
            if ($base > $remaining + $tolerance) {
                throw ValidationException::withMessages(['amount' => __('Payment is more than the remaining :amount.', ['amount' => money($remaining, $b->base_currency)])]);
            }
            $applied = min($base, $remaining);

            $p = new DebtPayment(['customer_debt_id' => $debt->id, 'currency' => $currency, 'tendered_minor' => $tenderedMinor,
                'amount_minor' => $applied, 'exchange_rate' => $rate, 'method' => $method, 'received_by' => $by->id,
                'paid_at' => now(), 'note' => $note,
                'cash_session_id' => $method === 'cash' ? CashSession::withoutGlobalScopes()->where('business_id', $b->id)->whereNull('closed_at')->latest('id')->value('id') : null]);
            $p->business_id = $b->id;
            $p->save();

            $debt->paid_minor += $applied;
            if ($debt->remainingMinor() <= 0) {
                $debt->status = 'paid';
            }
            $debt->save();

            if ($debt->order_id) {
                $order = Order::withoutGlobalScopes()->whereKey($debt->order_id)->lockForUpdate()->first();
                if ($order) {
                    $order->paid_minor = min($order->total_minor, $order->paid_minor + $applied);
                    $order->payment_status = $order->paid_minor >= $order->total_minor ? 'paid' : 'credit';
                    $order->save();
                }
            }

            $this->ledger->record($b->id, 'in', 'debt_payment', $applied, $p, $method);
            $this->audit->business('debt.payment_recorded', $debt, ['amount' => $applied], $b->id);

            return $p;
        });
    }

    public function reminderMessage(CustomerDebt $debt, string $locale): string
    {
        $b = $debt->business;
        $amount = Money::format($debt->remainingMinor(), $b->base_currency);
        $name = $debt->customer->name;
        $shop = $locale === 'km' && $b->name_km ? $b->name_km : $b->name;
        $due = $debt->due_date ? $debt->due_date->format('d/m/Y') : null;

        if ($locale === 'km') {
            return "សួស្តី {$name}! នេះជាការរំលឹកពី {$shop}៖ សមតុល្យនៅជំពាក់គឺ {$amount}"
                .($due ? " (ថ្ងៃកំណត់ {$due})" : '').'។ សូមអរគុណ!';
        }

        return "Hello {$name}, this is a friendly reminder from {$shop}: your outstanding balance is {$amount}"
            .($due ? " (due {$due})" : '').'. Thank you!';
    }
}
