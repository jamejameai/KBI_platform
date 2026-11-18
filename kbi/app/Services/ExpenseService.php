<?php

namespace App\Services;

use App\Models\Business;
use App\Models\CashSession;
use App\Models\Expense;
use App\Models\User;
use App\Support\Money;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class ExpenseService
{
    public function __construct(private LedgerService $ledger, private AuditLogger $audit) {}

    /** @param array{amount:string, currency:string, spent_on:string, expense_category_id?:int|null, branch_id?:int|null, description?:string|null, paid_from_cash_drawer?:bool} $data */
    public function record(Business $b, array $data, User $by, ?UploadedFile $receipt = null): Expense
    {
        try {
            $amount = Money::parse($data['amount'], $data['currency']);
        } catch (\InvalidArgumentException) {
            throw ValidationException::withMessages(['amount' => __('Enter a valid amount.')]);
        }
        if ($amount <= 0) {
            throw ValidationException::withMessages(['amount' => __('Enter an amount greater than zero.')]);
        }

        return DB::transaction(function () use ($b, $data, $by, $receipt, $amount) {
            $rate = $b->currentRate();
            $catId = ! empty($data['expense_category_id']) ? $b->expenseCategories()->whereKey($data['expense_category_id'])->value('id') : null;
            $branchId = ! empty($data['branch_id']) ? $b->branches()->whereKey($data['branch_id'])->value('id') : null;
            $fromDrawer = (bool) ($data['paid_from_cash_drawer'] ?? false);

            $e = new Expense([
                'branch_id' => $branchId,
                'expense_category_id' => $catId,
                'currency' => $data['currency'],
                'amount_minor' => $amount,
                'base_amount_minor' => Money::convert($amount, $data['currency'], $b->base_currency, $rate),
                'exchange_rate' => $rate,
                'spent_on' => $data['spent_on'],
                'description' => $data['description'] ?? null,
                'paid_from_cash_drawer' => $fromDrawer,
                'user_id' => $by->id,
                'cash_session_id' => $fromDrawer ? CashSession::withoutGlobalScopes()->where('business_id', $b->id)
                    ->when($branchId, fn ($q) => $q->where('branch_id', $branchId))->whereNull('closed_at')->value('id') : null,
            ]);
            $e->business_id = $b->id;
            if ($receipt) {
                // Private disk: receipts are only served through an authorised route.
                $e->receipt_path = $receipt->store("receipts/{$b->id}", 'local');
            }
            $e->save();
            $this->ledger->record($b->id, 'out', 'expense', $e->base_amount_minor, $e, $fromDrawer ? 'cash' : null, $branchId,
                Carbon::parse($data['spent_on'])->setTimeFrom(now()));
            $this->audit->business('expense.recorded', $e, ['amount' => $e->base_amount_minor], $b->id);

            return $e;
        });
    }

    public function void(Expense $e, string $reason, User $by): void
    {
        if ($e->voided_at) {
            throw ValidationException::withMessages(['expense' => __('Already voided.')]);
        }
        if (trim($reason) === '') {
            throw ValidationException::withMessages(['reason' => __('Please give a reason.')]);
        }
        DB::transaction(function () use ($e, $reason) {
            $e->forceFill(['voided_at' => now(), 'void_reason' => mb_substr($reason, 0, 250)])->save();
            $this->ledger->record($e->business_id, 'in', 'expense_void', $e->base_amount_minor, $e, null, $e->branch_id);
            $this->audit->business('expense.voided', $e, ['reason' => $reason], $e->business_id);
        });
    }
}
