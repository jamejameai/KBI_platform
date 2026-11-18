<?php

namespace App\Services;

use App\Models\Business;
use App\Models\Plan;
use App\Models\Subscription;

/**
 * Plan entitlements. When a subscription lapses the business falls back to
 * the default (free) plan's limits — data is never deleted and owners can
 * always view and export their records.
 */
class EntitlementService
{
    private array $cache = [];

    public function subscription(Business $b): ?Subscription
    {
        return Subscription::query()->where('business_id', $b->id)->latest('id')->with('plan.entitlements')->first();
    }

    public function effectivePlan(Business $b): ?Plan
    {
        return $this->cache[$b->id] ??= (function () use ($b) {
            $sub = $this->subscription($b);
            if ($sub && $sub->isCurrent() && $sub->plan) {
                return $sub->plan;
            }

            return Plan::query()->where('is_default', true)->with('entitlements')->first();
        })();
    }

    public function isLapsed(Business $b): bool
    {
        $sub = $this->subscription($b);

        return ! $sub || ! $sub->isCurrent();
    }

    public function value(Business $b, string $key): ?string
    {
        $plan = $this->effectivePlan($b);
        if (! $plan) {
            return null; // no plans configured: unrestricted (development)
        }
        $map = $plan->entitlementMap();

        return array_key_exists($key, $map) ? $map[$key] : (config("kbi.entitlements.$key.type") === 'feature' ? '0' : null);
    }

    public function allows(Business $b, string $feature): bool
    {
        if (! $this->effectivePlan($b)) {
            return true;
        }

        return $this->value($b, $feature) === '1';
    }

    /** null = unlimited */
    public function limit(Business $b, string $key): ?int
    {
        $v = $this->value($b, $key);

        return $v === null ? null : (int) $v;
    }

    public function withinLimit(Business $b, string $key, int $currentCount): bool
    {
        $limit = $this->limit($b, $key);

        return $limit === null || $currentCount < $limit;
    }

    public function flush(): void
    {
        $this->cache = [];
    }
}
