<?php

namespace Tests;

use App\Enums\OrderStatus;
use App\Models\Business;
use App\Models\BusinessType;
use App\Models\DiningTable;
use App\Models\Membership;
use App\Models\Order;
use App\Models\Plan;
use App\Models\ProductVariant;
use App\Models\User;
use App\Services\BusinessRegistrar;
use App\Services\OrderService;
use App\Services\ProductService;
use App\Support\CurrentBusiness;
use Database\Seeders\ReferenceDataSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Foundation\Testing\TestCase as BaseTestCase;

abstract class TestCase extends BaseTestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(ReferenceDataSeeder::class);
        $this->withoutVite();
    }

    /** @return array{0: Business, 1: User} */
    protected function makeBusiness(string $type = 'restaurant', array $attrs = [], ?string $plan = 'professional'): array
    {
        $owner = User::factory()->create();
        app(CurrentBusiness::class)->clear();
        $b = app(BusinessRegistrar::class)->create($owner, array_merge([
            'name' => 'Shop '.$owner->id,
            'default_locale' => 'en',
            'business_type_id' => BusinessType::query()->where('key', $type)->value('id'),
            'plan_id' => $plan ? Plan::query()->where('slug', $plan)->value('id') : null,
        ], $attrs));
        // Paid plans start trialing, which counts as current for entitlements.
        $b->forceFill(['menu_published' => true, 'online_ordering_enabled' => true, 'payment_methods' => ['cash', 'bank_transfer', 'khqr']])->save();

        return [$b->fresh(), $owner];
    }

    protected function addMember(Business $b, string $role, array $branchIds = []): User
    {
        $u = User::factory()->create();
        $m = new Membership(['role' => $role, 'status' => 'active', 'joined_at' => now()]);
        $m->business_id = $b->id;
        $m->user_id = $u->id;
        $m->save();
        $m->branches()->sync($branchIds);

        return $u;
    }

    /** Bind tenant + auth exactly as the EnsureBusinessMember middleware would (for Livewire::test). */
    protected function actAs(User $u, Business $b): static
    {
        $this->actingAs($u);
        app(CurrentBusiness::class)->set($b, $u->membershipFor($b));

        return $this;
    }

    protected function clearTenant(): void
    {
        app(CurrentBusiness::class)->clear();
    }

    protected function product(Business $b, User $by, string $price = '2.00', string $cost = '0.80', int $stock = 50, array $extra = []): ProductVariant
    {
        $p = app(CurrentBusiness::class)->runAs($b, fn () => app(ProductService::class)->save($b, null, array_merge([
            'name_en' => 'Item '.uniqid(), 'type' => 'goods', 'is_available' => true, 'show_on_menu' => true, 'track_stock' => true,
            'variants' => [['price' => $price, 'cost' => $cost, 'initial_stock' => $stock, 'low_stock_threshold' => 5]],
        ], $extra), $by));

        return $p->variants->first();
    }

    protected function table(Business $b): DiningTable
    {
        return $b->tables()->create(['name' => 'T'.random_int(1, 9999), 'is_active' => true]);
    }

    protected function posSale(Business $b, User $by, array $items, array $extra = []): Order
    {
        return app(CurrentBusiness::class)->runAs($b, fn () => app(OrderService::class)
            ->place($b, array_merge(['items' => $items], $extra), 'pos', $by, null, OrderStatus::Completed));
    }
}
