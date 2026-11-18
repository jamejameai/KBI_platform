<?php

namespace App\Services;

use App\Models\FinancialTransaction;
use Illuminate\Database\Eloquent\Model;

/** Writes the append-only cash ledger used for cash-flow reporting. */
class LedgerService
{
    public function record(int $businessId, string $direction, string $type, int $amountMinor, Model $reference,
        ?string $method = null, ?int $branchId = null, $occurredAt = null): FinancialTransaction
    {
        $t = new FinancialTransaction([
            'branch_id' => $branchId,
            'direction' => $direction,
            'type' => $type,
            'method' => $method,
            'amount_minor' => abs($amountMinor),
            'reference_type' => class_basename($reference),
            'reference_id' => $reference->getKey(),
            'user_id' => auth()->id(),
            'occurred_at' => $occurredAt ?? now(),
        ]);
        $t->business_id = $businessId;
        $t->save();

        return $t;
    }
}
