<?php

namespace App\Support;

use App\Models\Business;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Tenant isolation for business-owned models.
 *
 *  - While a business is bound (authenticated portal, public menu), all queries
 *    are constrained to it, so `Model::find($idFromAnotherBusiness)` is null.
 *  - New records inherit the bound business_id; writing a record for a
 *    different business while one is bound throws.
 */
trait BelongsToBusiness
{
    public static function bootBelongsToBusiness(): void
    {
        static::addGlobalScope('business', function (Builder $builder) {
            $tenant = app(CurrentBusiness::class);
            if ($tenant->has()) {
                $builder->where($builder->getModel()->qualifyColumn('business_id'), $tenant->id());
            }
        });

        static::creating(function ($model) {
            // Child records (e.g. modifier options) may derive the tenant from their parent.
            if (! $model->business_id && method_exists($model, 'resolveBusinessId')) {
                $model->business_id = $model->resolveBusinessId();
            }
            $tenant = app(CurrentBusiness::class);
            if ($tenant->has()) {
                if ($model->business_id && (int) $model->business_id !== $tenant->id()) {
                    throw new \LogicException('Cross-tenant write blocked.');
                }
                $model->business_id ??= $tenant->id();
            }
            if (! $model->business_id) {
                throw new \LogicException(static::class.' requires a business_id.');
            }
        });

        static::updating(function ($model) {
            if ($model->isDirty('business_id')) {
                throw new \LogicException('business_id is immutable.');
            }
        });
    }

    public function business(): BelongsTo
    {
        return $this->belongsTo(Business::class);
    }
}
