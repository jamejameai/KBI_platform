<?php

namespace App\Support;

use App\Models\Plan;
use Illuminate\Support\Collection;

/**
 * Home pricing as a growth path: the first plan lists everything it includes; every later plan lists
 * only what it adds to the plan before (a raised limit or a newly enabled feature). Labels come from
 * config('kbi.entitlements') and are translated; a missing limit means unlimited, a missing feature off.
 */
final class PlanPath
{
    /**
     * @param  Collection<int, Plan>  $plans  active public plans in display order, with entitlements loaded
     * @return list<array{plan: Plan, after: ?string, unlocks: list<string>, featured: bool}>
     */
    public static function steps(Collection $plans): array
    {
        $plans = $plans->values();
        $featured = $plans->count() > 2 ? $plans->sortByDesc('price_minor')->skip(1)->first()?->id : null;
        $steps = [];
        $previous = null;

        foreach ($plans as $plan) {
            $now = self::values($plan);
            $before = $previous ? self::values($previous) : null;
            $unlocks = [];
            foreach (config('kbi.entitlements') as $key => $definition) {
                if ($before !== null && $now[$key] === $before[$key]) {
                    continue;
                }
                if ($definition['type'] === 'feature') {
                    if ($now[$key] === '1') {
                        $unlocks[] = __($definition['label']);
                    }

                    continue;
                }
                $unlocks[] = ($now[$key] ?? __('Unlimited')).' · '.__($definition['label']);
            }
            $steps[] = ['plan' => $plan, 'after' => $previous?->name(), 'unlocks' => $unlocks, 'featured' => $plan->id === $featured];
            $previous = $plan;
        }

        return $steps;
    }

    /** @return array<string, ?string> every entitlement key → its value for this plan ('0'/'1' for features, null = unlimited) */
    private static function values(Plan $plan): array
    {
        $map = $plan->entitlementMap();

        return collect(config('kbi.entitlements'))
            ->map(fn (array $definition, string $key) => array_key_exists($key, $map) ? $map[$key] : ($definition['type'] === 'feature' ? '0' : null))
            ->all();
    }
}
