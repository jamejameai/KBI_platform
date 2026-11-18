<?php

namespace App\Models;

use App\Support\AppendOnly;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class InventoryMovement extends TenantModel
{
    use AppendOnly;

    public const UPDATED_AT = null;

    public function variant(): BelongsTo
    {
        return $this->belongsTo(ProductVariant::class, 'product_variant_id');
    }

    public function branch(): BelongsTo
    {
        return $this->belongsTo(Branch::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
