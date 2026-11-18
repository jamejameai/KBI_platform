<?php

namespace App\Livewire\Portal;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Customer;
use App\Models\CustomerDebt;
use App\Services\DebtService;
use App\Services\ReportService;
use App\Support\Money;
use Illuminate\Validation\ValidationException;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;

#[Layout('components.layouts.portal')]
#[Title('Debt book')]
class Debts extends Component
{
    use InteractsWithBusiness;

    protected string $permission = 'debts.manage';

    #[Url(except: 'open')]
    public string $filter = 'open';

    public $payDebtId = null;

    public string $payAmount = '';

    public string $payCurrency = 'USD';

    public string $payMethod = 'cash';

    public bool $showNew = false;

    public array $new = ['customer_id' => '', 'amount' => '', 'due_date' => '', 'note' => ''];

    public $reminderId = null;

    public function startPay(int $id): void
    {
        $d = CustomerDebt::query()->findOrFail($id);
        $this->payDebtId = $d->id;
        $this->payCurrency = $this->currency();
        $this->payAmount = Money::toDecimalString($d->remainingMinor(), $this->currency());
    }

    public function pay(DebtService $svc): void
    {
        $this->authorizeTo('debts.manage');
        $this->validate(['payAmount' => ['required'], 'payCurrency' => ['required', 'in:USD,KHR'], 'payMethod' => ['required', 'in:cash,bank_transfer,khqr,aba_payway,card']]);
        try {
            $minor = Money::parse($this->payAmount, $this->payCurrency);
        } catch (\InvalidArgumentException) {
            throw ValidationException::withMessages(['payAmount' => __('Enter a valid amount.')]);
        }
        $svc->recordPayment(CustomerDebt::query()->findOrFail((int) $this->payDebtId), $minor, $this->payCurrency, $this->payMethod, auth()->user());
        $this->reset('payDebtId', 'payAmount');
        $this->toast(__('Payment recorded. It is not counted as a new sale.'));
    }

    public function createDebt(DebtService $svc): void
    {
        $this->authorizeTo('debts.manage');
        $this->validate(['new.customer_id' => ['required', 'integer'], 'new.amount' => ['required'], 'new.due_date' => ['nullable', 'date'], 'new.note' => ['nullable', 'string', 'max:250']]);
        try {
            $minor = Money::parse($this->new['amount'], $this->currency());
        } catch (\InvalidArgumentException) {
            throw ValidationException::withMessages(['new.amount' => __('Enter a valid amount.')]);
        }
        $svc->createManual($this->business(), Customer::query()->findOrFail((int) $this->new['customer_id']), $minor, $this->new['due_date'] ?: null, $this->new['note'] ?: null, auth()->user());
        $this->reset('showNew', 'new');
        $this->toast(__('Debt added.'));
    }

    public function render(ReportService $reports, DebtService $svc)
    {
        $debts = CustomerDebt::query()->with('customer')
            ->when($this->filter === 'open', fn ($q) => $q->where('status', 'open'))
            ->when($this->filter === 'overdue', fn ($q) => $q->where('status', 'open')->whereNotNull('due_date')->where('due_date', '<', now()->toDateString()))
            ->when($this->filter === 'paid', fn ($q) => $q->where('status', 'paid'))
            ->orderByRaw('CASE WHEN due_date IS NULL THEN 1 ELSE 0 END')->orderBy('due_date')->latest('id')->limit(300)->get();
        $reminder = $this->reminderId ? CustomerDebt::query()->with('customer')->find((int) $this->reminderId) : null;

        return view('livewire.portal.debts', [
            'debts' => $debts,
            'totals' => $reports->debtTotals($this->business()),
            'customers' => $this->showNew ? Customer::query()->orderBy('name')->get() : collect(),
            'reminder' => $reminder,
            'reminderKm' => $reminder ? $svc->reminderMessage($reminder, 'km') : '',
            'reminderEn' => $reminder ? $svc->reminderMessage($reminder, 'en') : '',
        ]);
    }
}
