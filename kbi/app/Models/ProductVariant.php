<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class ProductVariant extends TenantModel
{
    protected function casts(): array
    {
        return ['is_default' => 'boolean', 'is_active' => 'boolean'];
    }

    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class);
    }

    public function stockLevels(): HasMany
    {
        return $this->hasMany(StockLevel::class);
    }

    public function movements(): HasMany
    {
        return $this->hasMany(InventoryMovement::class);
    }

    public function stockAt(?int $branchId = null): int
    {
        $q = $this->stockLevels();
        if ($branchId) {
            $q->where('branch_id', $branchId);
        }

        return (int) $q->sum('quantity');
    }

    public function label(): string
    {
        $p = $this->product ? loc($this->product) : '';

        return $this->is_default ? $p : trim($p.' · '.loc($this));
    }
}
