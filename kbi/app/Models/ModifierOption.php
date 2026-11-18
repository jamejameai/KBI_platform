<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Relations\BelongsTo;

class ModifierOption extends TenantModel
{
    protected function casts(): array
    {
        return ['is_default' => 'boolean', 'is_available' => 'boolean'];
    }

    /** Options always belong to their group's business. */
    public function resolveBusinessId(): ?int
    {
        return ModifierGroup::withoutGlobalScopes()->whereKey($this->modifier_group_id)->value('business_id');
    }

    public function group(): BelongsTo
    {
        return $this->belongsTo(ModifierGroup::class, 'modifier_group_id');
    }
}
