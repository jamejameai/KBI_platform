<?php

namespace App\Services;

use App\Models\Branch;
use App\Models\Business;
use App\Models\BusinessType;
use App\Models\Membership;
use App\Models\Plan;
use App\Models\Subscription;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class BusinessRegistrar
{
    public function __construct(private AuditLogger $audit) {}

    /**
     * Sign-up from the web or the phone app: a new user who owns a new business.
     *
     * @param  array{name: string, email: string, phone?: ?string, password: string, locale: string,
     *     business_name: string, business_type_id: int, plan_id?: ?int}  $data
     */
    public function signUp(array $data): User
    {
        return DB::transaction(function () use ($data) {
            $phone = ($data['phone'] ?? null) ?: null;
            $user = User::create(['name' => $data['name'], 'email' => Str::lower($data['email']), 'phone' => $phone,
                'password' => $data['password'], 'locale' => $data['locale']]);
            $this->create($user, ['name' => $data['business_name'], 'business_type_id' => $data['business_type_id'],
                'phone' => $phone, 'plan_id' => $data['plan_id'] ?? null, 'default_locale' => $data['locale']]);

            return $user;
        });
    }

    /**
     * Create a business workspace owned by $owner: main branch, owner
     * membership, starter categories and a trial subscription.
     */
    public function create(User $owner, array $data): Business
    {
        return DB::transaction(function () use ($owner, $data) {
            $type = BusinessType::query()->findOrFail($data['business_type_id']);

            $business = new Business([
                'name' => $data['name'],
                'name_km' => $data['name_km'] ?? null,
                'phone' => $data['phone'] ?? null,
                'address' => $data['address'] ?? null,
                'business_type_id' => $type->id,
                'base_currency' => $data['base_currency'] ?? 'USD',
                'default_locale' => $data['default_locale'] ?? 'km',
            ]);
            $business->slug = $this->uniqueSlug($data['slug'] ?? $data['name']);
            $business->owner_user_id = $owner->id;
            $business->status = 'active';
            $business->is_demo = (bool) ($data['is_demo'] ?? false);
            $business->menu_published = false;
            $business->payment_methods = ['cash'];
            $business->save();

            $branch = new Branch(['name' => $data['branch_name'] ?? 'Main', 'is_main' => true, 'is_active' => true]);
            $branch->business_id = $business->id;
            $branch->save();

            $m = new Membership(['role' => 'owner', 'status' => 'active', 'joined_at' => now()]);
            $m->business_id = $business->id;
            $m->user_id = $owner->id;
            $m->save();

            foreach ([['Rent', 'ថ្លៃជួល'], ['Ingredients & stock', 'គ្រឿងផ្សំ និងស្តុក'], ['Salaries', 'ប្រាក់ខែ'],
                ['Utilities', 'ទឹកភ្លើង'], ['Other', 'ផ្សេងៗ']] as [$en, $km]) {
                $business->expenseCategories()->create(['name_en' => $en, 'name_km' => $km]);
            }

            $this->startSubscription($business, $data['plan_id'] ?? null);

            $owner->forceFill(['current_business_id' => $business->id])->save();

            $this->audit->business('business.created', $business, ['type' => $type->key], $business->id);

            // Reload so column defaults (tax, stock policy, flags…) are present on the model.
            return $business->fresh();
        });
    }

    private function startSubscription(Business $business, ?int $planId): void
    {
        $plan = $planId ? Plan::query()->where('is_active', true)->find($planId) : null;
        $plan ??= Plan::query()->where('is_default', true)->first();
        if (! $plan) {
            return;
        }
        $sub = new Subscription(['plan_id' => $plan->id]);
        $sub->business_id = $business->id;
        if ($plan->price_minor > 0 && $plan->trial_days > 0) {
            $sub->status = 'trialing';
            $sub->trial_ends_at = now()->addDays($plan->trial_days);
        } elseif ($plan->price_minor > 0) {
            // Paid plan without trial waits for payment; free plan limits apply meanwhile.
            $sub->status = 'past_due';
        } else {
            $sub->status = 'active';
            $sub->current_period_start = now();
            $sub->current_period_end = null; // free plan does not expire
        }
        $sub->save();
    }

    public function uniqueSlug(string $source): string
    {
        $base = Str::slug(Str::ascii($source)) ?: 'shop';
        $base = Str::limit($base, 60, '');
        $slug = $base;
        while (Business::withTrashed()->where('slug', $slug)->exists() || in_array($slug, ['app', 'admin', 'api'], true)) {
            $slug = $base.'-'.Str::lower(Str::random(4));
        }

        return $slug;
    }
}
