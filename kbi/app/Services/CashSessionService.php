<?php

namespace App\Services;

use App\Models\Branch;
use App\Models\Business;
use App\Models\CashSession;
use App\Models\DebtPayment;
use App\Models\Expense;
use App\Models\Payment;
use App\Models\Refund;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/** Cash drawer sessions with expected-vs-counted reconciliation (base currency). */
class CashSessionService
{
    public function __construct(private AuditLogger $audit) {}

    public function open(Business $b, Branch $branch, int $floatMinor, User $by): CashSession
    {
        if ((int) $branch->business_id !== $b->id) {
            throw new \LogicException('Cross-tenant branch.');
        }
        if (CashSession::withoutGlobalScopes()->where('business_id', $b->id)->where('branch_id', $branch->id)->whereNull('closed_at')->exists()) {
            throw ValidationException::withMessages(['session' => __('A cash session is already open for this branch.')]);
        }
        if ($floatMinor < 0) {
            throw ValidationException::withMessages(['float' => __('Opening cash cannot be negative.')]);
        }
        $s = new CashSession(['branch_id' => $branch->id, 'opened_by' => $by->id, 'opening_float_minor' => $floatMinor, 'opened_at' => now()]);
        $s->business_id = $b->id;
        $s->save();
        $this->audit->business('cash.session_opened', $s, ['float' => $floatMinor], $b->id);

        return $s;
    }

    public function expected(CashSession $s): int
    {
        $in = (int) Payment::withoutGlobalScopes()->where('cash_session_id', $s->id)->where('status', 'verified')->where('method', 'cash')->sum('amount_minor')
            + (int) DebtPayment::withoutGlobalScopes()->where('cash_session_id', $s->id)->where('method', 'cash')->sum('amount_minor');
        $out = (int) Refund::withoutGlobalScopes()->where('cash_session_id', $s->id)->where('method', 'cash')->sum('amount_minor')
            + (int) Expense::withoutGlobalScopes()->where('cash_session_id', $s->id)->whereNull('voided_at')->sum('base_amount_minor');

        return $s->opening_float_minor + $in - $out;
    }

    public function close(CashSession $s, int $countedMinor, ?string $note, User $by): CashSession
    {
        return DB::transaction(function () use ($s, $countedMinor, $note, $by) {
            $s = CashSession::withoutGlobalScopes()->whereKey($s->id)->lockForUpdate()->firstOrFail();
            if ($s->closed_at) {
                throw ValidationException::withMessages(['session' => __('This session is already closed.')]);
            }
            $expected = $this->expected($s);
            $s->forceFill(['closed_at' => now(), 'closed_by' => $by->id, 'expected_cash_minor' => $expected,
                'counted_cash_minor' => $countedMinor, 'difference_minor' => $countedMinor - $expected, 'note' => $note])->save();
            $this->audit->business('cash.session_closed', $s, ['expected' => $expected, 'counted' => $countedMinor], $s->business_id);

            return $s;
        });
    }
}
