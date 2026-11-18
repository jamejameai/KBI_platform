<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

class CustomerDebt extends TenantModel
{
    protected function casts(): array
    {
        return ['due_date' => 'date'];
    }

    /** Store a pure Y-m-d date so comparisons behave the same on SQLite and MySQL. */
    public function setDueDateAttribute($value): void
    {
        $this->attributes['due_date'] = $value ? Carbon::parse($value)->toDateString() : null;
    }

    public function customer(): BelongsTo
    {
        return $this->belongsTo(Customer::class)->withTrashed();
    }

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class);
    }

    public function payments(): HasMany
    {
        return $this->hasMany(DebtPayment::class)->latest('paid_at');
    }

    public function remainingMinor(): int
    {
        return $this->amount_minor - $this->paid_minor;
    }

    public function isOverdue(): bool
    {
        return $this->status === 'open' && $this->due_date && $this->due_date->endOfDay()->isPast();
    }
}
