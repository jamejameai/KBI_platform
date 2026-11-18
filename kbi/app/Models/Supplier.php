<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;

class Supplier extends TenantModel
{
    use SoftDeletes;

    public function purchases(): HasMany
    {
        return $this->hasMany(Purchase::class);
    }
}
