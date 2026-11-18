<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Plan extends Model
{
    protected $guarded = ['id'];

    protected function casts(): array
    {
        return ['is_active' => 'boolean', 'is_public' => 'boolean', 'is_default' => 'boolean'];
    }

    public function entitlements(): HasMany
    {
        return $this->hasMany(PlanEntitlement::class);
    }

    /** @return array<string, string|null> */
    public function entitlementMap(): array
    {
        return $this->entitlements->pluck('value', 'key')->all();
    }

    public function name(): string
    {
        return loc($this);
    }
}
