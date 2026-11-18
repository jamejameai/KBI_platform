<?php

namespace App\Models;

use App\Support\AppendOnly;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class DebtPayment extends TenantModel
{
    use AppendOnly;

    protected function casts(): array
    {
        return ['paid_at' => 'datetime'];
    }

    public function debt(): BelongsTo
    {
        return $this->belongsTo(CustomerDebt::class, 'customer_debt_id');
    }

    public function receiver(): BelongsTo
    {
        return $this->belongsTo(User::class, 'received_by');
    }
}
