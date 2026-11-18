<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Relations\BelongsTo;

class ExchangeRate extends TenantModel
{
    protected function casts(): array
    {
        return ['effective_at' => 'datetime', 'khr_per_usd' => 'string'];
    }

    public function setter(): BelongsTo
    {
        return $this->belongsTo(User::class, 'set_by');
    }
}
