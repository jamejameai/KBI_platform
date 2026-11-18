<?php

namespace App\Models;

use App\Support\Permissions;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;

/**
 * A user's role inside one business. Not tenant-scoped automatically because
 * it is resolved before a tenant is bound; always query through a Business or User.
 */
class Membership extends Model
{
    protected $guarded = ['id', 'business_id', 'user_id'];

    protected function casts(): array
    {
        return ['permissions' => 'array', 'joined_at' => 'datetime', 'revoked_at' => 'datetime'];
    }

    public function business(): BelongsTo
    {
        return $this->belongsTo(Business::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function branches(): BelongsToMany
    {
        return $this->belongsToMany(Branch::class, 'membership_branch')->withoutGlobalScopes();
    }

    public function can(string $permission): bool
    {
        return Permissions::allows($this, $permission);
    }

    /** Branch ids this member may operate in; null = all branches. */
    public function branchIds(): ?array
    {
        if ($this->role === 'owner') {
            return null;
        }
        $ids = $this->branches()->pluck('branches.id')->all();

        return $ids ?: null;
    }

    public function canAccessBranch(?int $branchId): bool
    {
        $ids = $this->branchIds();

        return $ids === null || $branchId === null || in_array($branchId, $ids, true);
    }
}
