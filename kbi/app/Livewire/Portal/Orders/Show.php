<?php

namespace App\Livewire\Portal\Orders;

use App\Enums\OrderStatus;
use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Customer;
use App\Models\Order;
use App\Models\Payment;
use App\Services\DebtService;
use App\Services\OrderService;
use App\Services\PaymentService;
use App\Services\RefundService;
use App\Support\Money;
use Illuminate\Validation\ValidationException;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Locked;
use Livewire\Component;

#[Layout('components.layouts.portal')]
class Show extends Component
{
    use InteractsWithBusiness;

    protected string $permission = 'orders.view';

    #[Locked]
    public int $orderId;

    public string $note = '';

    // payment form
    public bool $showPay = false;

    public string $payMethod = 'cash';

    public string $payCurrency = 'USD';

    public string $payAmount = '';

    public string $payReference = '';

    // verify
    /** Pending payment being verified (also drives the dialog; false/null = closed). */
    public $verifyId = null;

    public string $verifyReference = '';

    // credit
    public bool $showCredit = false;

    public ?int $creditCustomer = null;

    public string $creditDue = '';

    // refund
    public bool $showRefund = false;

    public string $refundAmount = '';

    public string $refundReason = '';

    public bool $refundRestock = true;

    public function mount(string $order): void
    {
        $o = Order::query()->findOrFail($order);
        abort_unless($this->membership()->canAccessBranch($o->branch_id), 403);
        $this->orderId = $o->id;
        $this->payCurrency = $o->currency;
    }

    private function order(): Order
    {
        $o = Order::query()->findOrFail($this->orderId);
        abort_unless($this->membership()->canAccessBranch($o->branch_id), 403);

        return $o;
    }

    private function run(callable $fn, string $ok): void
    {
        try {
            $fn();
            $this->toast($ok);
        } catch (ValidationException $e) {
            $this->toast(collect($e->errors())->flatten()->first(), 'error');
            throw $e;
        }
    }

    public function move(string $to, OrderService $orders): void
    {
        $target = OrderStatus::from($to);
        $this->authorizeTo(in_array($target, [OrderStatus::Cancelled], true) ? 'orders.cancel' : 'orders.manage');
        $this->run(fn () => $orders->transition($this->order(), $target, auth()->user(), $this->note ?: null), __('Order updated.'));
        $this->note = '';
    }

    public function openPay(): void
    {
        $o = $this->order();
        $this->payAmount = Money::toDecimalString($o->balanceMinor(), $o->currency);
        $this->payCurrency = $o->currency;
        $this->showPay = true;
    }

    public function updatedPayCurrency(): void
    {
        $o = $this->order();
        $this->payAmount = Money::toDecimalString(Money::convert($o->balanceMinor(), $o->currency, $this->payCurrency, $this->business()->currentRate()), $this->payCurrency);
    }

    public function recordPayment(PaymentService $payments): void
    {
        abort_unless($this->can('orders.manage') || $this->can('pos.use'), 403);
        $this->validate(['payMethod' => ['required', 'in:'.implode(',', array_keys(config('kbi.payment_methods')))],
            'payCurrency' => ['required', 'in:USD,KHR'], 'payAmount' => ['required'], 'payReference' => ['nullable', 'string', 'max:120']]);
        try {
            $minor = Money::parse($this->payAmount, $this->payCurrency);
        } catch (\InvalidArgumentException) {
            throw ValidationException::withMessages(['payAmount' => __('Enter a valid amount.')]);
        }
        $this->run(fn () => $payments->record($this->order(), $this->payMethod, $minor, $this->payCurrency, auth()->user(), $this->payReference ?: null),
            in_array($this->payMethod, PaymentService::DIGITAL, true) ? __('Payment recorded as pending until verified.') : __('Payment recorded.'));
        $this->reset('showPay', 'payReference');
    }

    public function verify(PaymentService $payments): void
    {
        $this->authorizeTo('payments.verify');
        $p = Payment::query()->where('order_id', $this->orderId)->findOrFail((int) $this->verifyId);
        $this->run(fn () => $payments->verifyManually($p, auth()->user(), $this->verifyReference), __('Payment verified.'));
        $this->reset('verifyId', 'verifyReference');
    }

    public function failPayment(int $id, PaymentService $payments): void
    {
        $this->authorizeTo('payments.verify');
        $p = Payment::query()->where('order_id', $this->orderId)->findOrFail($id);
        $this->run(fn () => $payments->markFailed($p, auth()->user()), __('Payment marked as failed.'));
    }

    public function putOnCredit(DebtService $debts): void
    {
        $this->authorizeTo('debts.manage');
        $this->validate(['creditCustomer' => ['required', 'integer'], 'creditDue' => ['nullable', 'date']]);
        $c = Customer::query()->findOrFail($this->creditCustomer);
        $this->run(fn () => $debts->createFromOrder($this->order(), $c, $this->creditDue ?: null, auth()->user()), __('Added to the debt book.'));
        $this->reset('showCredit');
    }

    public function refund(RefundService $refunds): void
    {
        $this->authorizeTo('refunds.process');
        $this->validate(['refundAmount' => ['required'], 'refundReason' => ['required', 'string', 'max:250']]);
        $o = $this->order();
        try {
            $minor = Money::parse($this->refundAmount, $o->currency);
        } catch (\InvalidArgumentException) {
            throw ValidationException::withMessages(['refundAmount' => __('Enter a valid amount.')]);
        }
        $this->run(fn () => $refunds->refund($o, $minor, $this->refundReason, $this->refundRestock, auth()->user()), __('Refund recorded.'));
        $this->reset('showRefund', 'refundReason');
    }

    public function render()
    {
        $o = Order::query()->with(['items.modifiers', 'history.user', 'payments', 'refunds.user', 'table', 'customer', 'branch', 'placedBy'])->findOrFail($this->orderId);
        $b = $this->business();
        if ($this->refundAmount === '') {
            $this->refundAmount = Money::toDecimalString(max(0, $o->paid_minor - $o->refunded_minor), $o->currency);
        }

        return view('livewire.portal.orders.show', [
            'o' => $o,
            'next' => $o->status->allowedNext(),
            'methods' => array_unique(array_merge(['cash'], $b->enabledPaymentMethods())),
            'customers' => $this->showCredit ? $b->customers()->orderBy('name')->limit(500)->get() : collect(),
            'rate' => $b->currentRate(),
        ])->title(__('Order').' '.$o->displayNumber());
    }
}
