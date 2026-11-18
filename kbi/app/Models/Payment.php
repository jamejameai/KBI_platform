<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Payment rows are only ever moved forward (pending → verified/failed).
 * Amounts are never edited; see PaymentService.
 */
class Payment extends TenantModel
{
    protected function casts(): array
    {
        return ['verified_at' => 'datetime'];
    }

    protected static function booted(): void
    {
        static::updating(function (self $p) {
            if ($p->isDirty(['amount_minor', 'tendered_minor', 'currency', 'order_id', 'exchange_rate'])) {
                throw new \LogicException('Payment amounts are immutable.');
            }
        });
        static::deleting(fn () => throw new \LogicException('Payments cannot be deleted.'));
    }

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class);
    }
}
