<?php

namespace Tests\Feature;

use App\Enums\OrderStatus;
use App\Events\OrderPlaced;
use App\Models\ModifierGroup;
use App\Models\Order;
use App\Models\StockLevel;
use App\Services\OrderService;
use App\Services\ProductService;
use App\Support\CurrentBusiness;
use Illuminate\Support\Facades\Event;
use Illuminate\Validation\ValidationException;
use Tests\TestCase;

class OrderEngineTest extends TestCase
{
    private function svc(): OrderService
    {
        return app(OrderService::class);
    }

    private function sizeGroup($b): ModifierGroup
    {
        $g = $b->modifierGroups()->create(['name_en' => 'Size', 'min_select' => 1, 'max_select' => 1]);
        foreach ([['Small', 0], ['Large', 50]] as $i => [$n, $d]) {
            $g->options()->create(['name_en' => $n, 'price_delta_minor' => $d, 'is_available' => true, 'sort' => $i]);
        }

        return $g->load('options');
    }

    public function test_qr_order_is_priced_on_the_server_and_ignores_browser_prices(): void
    {
        Event::fake([OrderPlaced::class]);
        [$b, $owner] = $this->makeBusiness();
        $g = $this->sizeGroup($b);
        $v = $this->product($b, $owner, '1.50', '0.50', 20, ['modifier_group_ids' => [$g->id]]);
        $large = $g->options->firstWhere('name_en', 'Large');
        $table = $this->table($b);

        $order = $this->svc()->place($b, ['items' => [['variant_id' => $v->id, 'quantity' => 2, 'modifiers' => [$large->id],
            'unit_price_minor' => 1, 'price' => 0]]], 'qr', null, $table);

        $this->assertSame(400, $order->total_minor, '2 × ($1.50 + $0.50)');
        $this->assertSame('dine_in', $order->fulfillment);
        $this->assertSame($table->id, $order->dining_table_id);
        $this->assertSame(OrderStatus::New, $order->status);
        $this->assertSame('Large', $order->items->first()->modifiers->first()->option_name_en);
        $this->assertSame(100, $order->cost_total_minor);
        Event::assertDispatched(OrderPlaced::class);
    }

    public function test_required_modifier_and_max_selection_are_enforced(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $g = $this->sizeGroup($b);
        $v = $this->product($b, $owner, '1.50', '0.50', 20, ['modifier_group_ids' => [$g->id]]);
        $table = $this->table($b);

        foreach ([[], $g->options->pluck('id')->all()] as $mods) {
            try {
                $this->svc()->place($b, ['items' => [['variant_id' => $v->id, 'quantity' => 1, 'modifiers' => $mods]]], 'qr', null, $table);
                $this->fail('Invalid modifier selection accepted');
            } catch (ValidationException $e) {
                $this->assertStringContainsString('Size', collect($e->errors())->flatten()->first());
            }
        }
        // An option from a group not attached to the product is rejected.
        $foreign = $b->modifierGroups()->create(['name_en' => 'Other', 'min_select' => 0, 'max_select' => 1]);
        $opt = $foreign->options()->create(['name_en' => 'X', 'price_delta_minor' => -1000, 'is_available' => true]);
        $this->expectException(ValidationException::class);
        $this->svc()->place($b, ['items' => [['variant_id' => $v->id, 'quantity' => 1, 'modifiers' => [$g->options->first()->id, $opt->id]]]], 'qr', null, $table);
    }

    public function test_unavailable_hidden_and_foreign_products_cannot_be_ordered_publicly(): void
    {
        [$b, $owner] = $this->makeBusiness();
        [$other, $otherOwner] = $this->makeBusiness();
        $hidden = $this->product($b, $owner, extra: ['show_on_menu' => false]);
        $off = $this->product($b, $owner, extra: ['is_available' => false]);
        $foreign = $this->product($other, $otherOwner);
        foreach ([$hidden, $off, $foreign] as $v) {
            try {
                $this->svc()->place($b, ['items' => [['variant_id' => $v->id, 'quantity' => 1]]], 'qr', null, $this->table($b));
                $this->fail('Order should be rejected');
            } catch (ValidationException) {
                $this->assertTrue(true);
            }
        }
        $this->assertSame(0, Order::withoutGlobalScopes()->where('business_id', $b->id)->count());
    }

    public function test_idempotency_key_prevents_duplicate_orders(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner);
        $table = $this->table($b);
        $input = ['items' => [['variant_id' => $v->id, 'quantity' => 1]], 'idempotency_key' => 'abc123abc123'];
        $first = $this->svc()->place($b, $input, 'qr', null, $table);
        $second = $this->svc()->place($b, $input, 'qr', null, $table);
        $this->assertSame($first->id, $second->id);
        $this->assertSame(1, Order::withoutGlobalScopes()->where('business_id', $b->id)->count());
    }

    public function test_order_numbers_are_sequential_per_business(): void
    {
        [$a, $ownerA] = $this->makeBusiness();
        [$b, $ownerB] = $this->makeBusiness();
        $va = $this->product($a, $ownerA);
        $vb = $this->product($b, $ownerB);
        $n1 = $this->posSale($a, $ownerA, [['variant_id' => $va->id, 'quantity' => 1]])->number;
        $n2 = $this->posSale($a, $ownerA, [['variant_id' => $va->id, 'quantity' => 1]])->number;
        $m1 = $this->posSale($b, $ownerB, [['variant_id' => $vb->id, 'quantity' => 1]])->number;
        $this->assertSame([1, 2, 1], [$n1, $n2, $m1]);
    }

    public function test_status_transitions_are_validated_and_recorded(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner);
        $o = $this->svc()->place($b, ['items' => [['variant_id' => $v->id, 'quantity' => 1]]], 'qr', null, $this->table($b));

        try {
            $this->svc()->transition($o, OrderStatus::Served, $owner);
            $this->fail('new → served must be rejected');
        } catch (ValidationException) {
            $this->assertTrue(true);
        }
        foreach ([OrderStatus::Accepted, OrderStatus::Preparing, OrderStatus::Ready, OrderStatus::Served, OrderStatus::Completed] as $s) {
            $o = $this->svc()->transition($o, $s, $owner);
        }
        $this->assertSame(['new', 'accepted', 'preparing', 'ready', 'served', 'completed'], $o->history()->pluck('to_status')->all());
        $this->assertNotNull($o->completed_at);
        $this->expectException(ValidationException::class);
        $this->svc()->transition($o, OrderStatus::Cancelled, $owner); // completed orders are refunded, not cancelled
    }

    public function test_stock_is_deducted_on_completion_and_restored_when_cancelled_after_acceptance(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, stock: 10);
        $stock = fn () => (int) StockLevel::withoutGlobalScopes()->where('product_variant_id', $v->id)->sum('quantity');

        $o = $this->svc()->place($b, ['items' => [['variant_id' => $v->id, 'quantity' => 3]]], 'qr', null, $this->table($b));
        $this->assertSame(10, $stock(), 'Placing does not deduct by default');
        $o = $this->svc()->transition($o, OrderStatus::Accepted, $owner);
        $o = $this->svc()->transition($o, OrderStatus::Completed, $owner);
        $this->assertSame(7, $stock());

        $b->forceFill(['stock_deduction' => 'on_accept'])->save();
        $o2 = $this->svc()->place($b->fresh(), ['items' => [['variant_id' => $v->id, 'quantity' => 2]]], 'qr', null, $this->table($b));
        $this->svc()->transition($o2, OrderStatus::Accepted, $owner);
        $this->assertSame(5, $stock());
        $this->svc()->transition($o2->fresh(), OrderStatus::Cancelled, $owner, 'Customer left');
        $this->assertSame(7, $stock());
    }

    public function test_negative_stock_policy_blocks_overselling_unless_allowed(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, stock: 2);
        try {
            $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 3]]);
            $this->fail('Oversell must be blocked');
        } catch (ValidationException $e) {
            $this->assertStringContainsString('Only 2', collect($e->errors())->flatten()->first());
        }
        $b->forceFill(['allow_negative_stock' => true])->save();
        $this->posSale($b->fresh(), $owner, [['variant_id' => $v->id, 'quantity' => 3]]);
        $this->assertSame(-1, (int) StockLevel::withoutGlobalScopes()->where('product_variant_id', $v->id)->sum('quantity'));
    }

    public function test_online_order_requires_contact_details_and_creates_a_customer(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner);
        try {
            $this->svc()->place($b, ['items' => [['variant_id' => $v->id, 'quantity' => 1]], 'fulfillment' => 'pickup'], 'online');
            $this->fail('Phone is required');
        } catch (ValidationException) {
            $this->assertTrue(true);
        }
        $o = $this->svc()->place($b, ['items' => [['variant_id' => $v->id, 'quantity' => 1]], 'fulfillment' => 'pickup',
            'customer_name' => 'Nita', 'customer_phone' => '012 345 678'], 'online');
        $this->assertSame('online', $o->channel);
        $this->assertNotNull($o->customer_id);
        $this->assertDatabaseHas('customers', ['business_id' => $b->id, 'name' => 'Nita']);
    }

    public function test_table_from_another_business_is_rejected(): void
    {
        [$b, $owner] = $this->makeBusiness();
        [$other] = $this->makeBusiness();
        $v = $this->product($b, $owner);
        $this->expectException(ValidationException::class);
        $this->svc()->place($b, ['items' => [['variant_id' => $v->id, 'quantity' => 1]]], 'qr', null, $this->table($other));
    }

    public function test_unpublished_menu_rejects_orders(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner);
        $b->forceFill(['menu_published' => false])->save();
        $this->expectException(ValidationException::class);
        $this->svc()->place($b->fresh(), ['items' => [['variant_id' => $v->id, 'quantity' => 1]]], 'qr', null, $this->table($b));
    }

    public function test_price_changes_never_rewrite_past_orders(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, '2.00');
        $o = $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 1]]);
        $originalName = $v->product->name_en;
        app(CurrentBusiness::class)->runAs($b, fn () => app(ProductService::class)->save($b, $v->product,
            ['name_en' => 'Renamed', 'type' => 'goods', 'variants' => [['id' => $v->id, 'price' => '9.99']]], $owner));
        $item = $o->items()->withoutGlobalScopes()->first();
        $this->assertSame(200, $item->unit_price_minor);
        $this->assertSame($originalName, $item->name_en);
    }
}
