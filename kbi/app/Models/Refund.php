<?php

namespace App\Models;

use App\Support\AppendOnly;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Refund extends TenantModel
{
    use AppendOnly;

    protected function casts(): array
    {
        return ['restocked' => 'boolean'];
    }

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
