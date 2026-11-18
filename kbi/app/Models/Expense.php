<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

class Expense extends TenantModel
{
    protected function casts(): array
    {
        return ['spent_on' => 'date', 'voided_at' => 'datetime', 'paid_from_cash_drawer' => 'boolean'];
    }

    protected static function booted(): void
    {
        static::updating(function (self $e) {
            if ($e->isDirty(['amount_minor', 'base_amount_minor', 'currency', 'exchange_rate'])) {
                throw new \LogicException('Expense amounts are immutable; void and re-enter instead.');
            }
        });
        static::deleting(fn () => throw new \LogicException('Expenses are voided, never deleted.'));
    }

    /** Store a pure Y-m-d date so range queries behave the same on SQLite and MySQL. */
    public function setSpentOnAttribute($value): void
    {
        $this->attributes['spent_on'] = $value ? Carbon::parse($value)->toDateString() : null;
    }

    public function category(): BelongsTo
    {
        return $this->belongsTo(ExpenseCategory::class, 'expense_category_id');
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function branch(): BelongsTo
    {
        return $this->belongsTo(Branch::class);
    }

    public function scopeValid(Builder $q): Builder
    {
        return $q->whereNull('voided_at');
    }
}
