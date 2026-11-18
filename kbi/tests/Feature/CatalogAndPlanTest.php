<?php

namespace Tests\Feature;

use App\Livewire\Portal\Products\Form;
use App\Livewire\Portal\Products\Index;
use App\Models\InventoryMovement;
use App\Models\Plan;
use App\Models\Product;
use App\Services\EntitlementService;
use App\Services\InventoryService;
use App\Services\OrderService;
use App\Services\ProductService;
use App\Services\SubscriptionService;
use App\Support\CurrentBusiness;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\ValidationException;
use Livewire\Livewire;
use Tests\TestCase;

/** Scenario 2 (restaurant setup) plus product/inventory/subscription rules. */
class CatalogAndPlanTest extends TestCase
{
    public function test_owner_creates_a_product_with_photo_variants_and_opening_stock(): void
    {
        Storage::fake('public');
        [$b, $owner] = $this->makeBusiness();
        $this->actAs($owner, $b);
        Livewire::test(Form::class)
            ->set('name_en', 'T-shirt')->set('name_km', 'អាវយឺត')
            ->set('variants.0.name_en', 'Small')->set('variants.0.price', '6.00')->set('variants.0.cost', '2.50')->set('variants.0.sku', 'TS-S')->set('variants.0.initial_stock', 10)
            ->call('addVariant')
            ->set('variants.1.name_en', 'Large')->set('variants.1.price', '7.00')->set('variants.1.cost', '3.00')->set('variants.1.sku', 'TS-L')->set('variants.1.initial_stock', 4)
            ->set('image', UploadedFile::fake()->image('shirt.jpg', 1600, 1600))
            ->call('save')->assertHasNoErrors()->assertRedirect(route('app.products'));

        $p = Product::query()->with('variants')->where('name_en', 'T-shirt')->firstOrFail();
        $this->assertCount(2, $p->variants);
        $this->assertSame(['TS-S' => 600, 'TS-L' => 700], $p->variants->pluck('price_minor', 'sku')->all());
        $this->assertSame(14, (int) $p->variants->sum(fn ($v) => $v->stockAt()));
        $this->assertStringEndsWith('.webp', $p->image_path, 'Images are re-encoded for low bandwidth');
        Storage::disk('public')->assertExists($p->image_path);
        $this->assertSame(2, InventoryMovement::query()->where('type', 'opening')->count());
    }

    public function test_duplicate_sku_is_rejected_within_a_business_only(): void
    {
        [$a, $ownerA] = $this->makeBusiness();
        [$b, $ownerB] = $this->makeBusiness();
        $this->product($a, $ownerA, extra: ['variants' => [['price' => '1', 'sku' => 'SAME']]]);
        $this->product($b, $ownerB, extra: ['variants' => [['price' => '1', 'sku' => 'SAME']]]); // other tenant: fine
        $this->expectException(ValidationException::class);
        $this->product($a, $ownerA, extra: ['variants' => [['price' => '1', 'sku' => 'SAME']]]);
    }

    public function test_products_with_history_are_archived_not_deleted(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner);
        $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 1]]);
        $this->actAs($owner, $b);
        Livewire::test(Index::class)->call('delete', $v->product_id);
        $this->assertNotNull(Product::query()->find($v->product_id));
        Livewire::test(Index::class)->call('archive', $v->product_id);
        $this->assertNotNull(Product::query()->find($v->product_id)->archived_at);
        $this->get(route('menu.show', $b->slug))->assertDontSee($v->product->name_en);

        $fresh = $this->product($b, $owner, stock: 0, extra: ['name_en' => 'Never sold']);
        Livewire::test(Index::class)->call('delete', $fresh->product_id);
        $this->assertNull(Product::query()->find($fresh->product_id));
    }

    public function test_csv_export_and_import_round_trip(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $this->product($b, $owner, '2.25', extra: ['name_en' => 'Lemon tea', 'name_km' => 'តែក្រូចឆ្មា', 'variants' => [['price' => '2.25', 'sku' => 'LT-1', 'initial_stock' => 3]]]);
        $this->actingAs($owner);
        $csv = $this->get(route('app.products.export'))->assertOk()->streamedContent();
        $this->assertStringContainsString('name_en,name_km,category,sku', $csv);
        $this->assertStringContainsString('តែក្រូចឆ្មា', $csv);

        $file = UploadedFile::fake()->createWithContent('p.csv', "name_en,price,sku,stock\nLemon tea,2.75,LT-1,0\nWater,0.50,W-1,24\n");
        $res = app(CurrentBusiness::class)->runAs($b, fn () => app(ProductService::class)->importCsv($b, $file, $owner));
        $this->assertSame(['created' => 1, 'updated' => 1], array_intersect_key($res, ['created' => 0, 'updated' => 0]));
        $this->assertSame(275, Product::withoutGlobalScopes()->where('name_en', 'Lemon tea')->first()->variants()->withoutGlobalScopes()->first()->price_minor);
    }

    public function test_purchases_update_weighted_average_cost_and_transfers_move_stock(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $main = $b->branches()->where('is_main', true)->first();
        $second = $b->branches()->create(['name' => 'Second', 'is_active' => true]);
        $v = $this->product($b, $owner, '5.00', '2.00', stock: 10);
        $inv = app(InventoryService::class);
        $inv->receivePurchase($b, ['branch_id' => $main->id, 'currency' => 'USD', 'paid' => true, 'items' => [['variant_id' => $v->id, 'quantity' => 10, 'unit_cost_minor' => 300]]], $owner);
        $this->assertSame(250, $v->fresh()->cost_minor, '(10×$2 + 10×$3) / 20');
        $inv->transfer($b, $v->fresh(), $main->id, $second->id, 5, null, $owner);
        $this->assertSame(15, $v->stockAt($main->id));
        $this->assertSame(5, $v->stockAt($second->id));
        $this->expectException(\LogicException::class);
        InventoryMovement::withoutGlobalScopes()->first()->update(['quantity' => 999]); // append-only
    }

    public function test_plan_limits_apply_and_lapsed_plans_fall_back_without_losing_data(): void
    {
        [$b, $owner] = $this->makeBusiness(plan: 'free');
        Plan::where('slug', 'free')->first()->entitlements()->where('key', 'max_products')->update(['value' => '1']);
        app(EntitlementService::class)->flush();
        $this->product($b, $owner);
        try {
            $this->product($b, $owner);
            $this->fail('Product limit not enforced');
        } catch (ValidationException) {
            $this->assertTrue(true);
        }
        // Free plan has no online store.
        $this->expectException(ValidationException::class);
        app(OrderService::class)->place($b, ['items' => [['variant_id' => $b->variants()->withoutGlobalScopes()->first()->id, 'quantity' => 1]],
            'fulfillment' => 'pickup', 'customer_name' => 'A', 'customer_phone' => '012345678'], 'online');
    }

    public function test_expired_trial_keeps_data_and_exports(): void
    {
        [$b, $owner] = $this->makeBusiness(plan: 'starter');
        $this->product($b, $owner);
        $b->subscription->update(['trial_ends_at' => now()->subDay()]);
        $this->assertSame(1, app(SubscriptionService::class)->expireLapsed());
        app(EntitlementService::class)->flush();
        $this->assertTrue(app(EntitlementService::class)->isLapsed($b));
        $this->assertSame('free', app(EntitlementService::class)->effectivePlan($b)->slug);
        $this->actingAs($owner)->get(route('app.products.export'))->assertOk();
        $this->actingAs($owner)->get(route('app.dashboard'))->assertOk()->assertSee('Your plan has ended');
        $this->assertSame(1, $b->products()->count());
    }
}
