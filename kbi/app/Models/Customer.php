<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;

class Customer extends TenantModel
{
    use SoftDeletes;

    public function debts(): HasMany
    {
        return $this->hasMany(CustomerDebt::class);
    }

    public function orders(): HasMany
    {
        return $this->hasMany(Order::class);
    }

    public function outstandingMinor(): int
    {
        return (int) $this->debts()->where('status', 'open')->sum(\DB::raw('amount_minor - paid_minor'));
    }
}
