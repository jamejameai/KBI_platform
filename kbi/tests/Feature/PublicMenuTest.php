<?php

namespace Tests\Feature;

use App\Livewire\Menu\Storefront;
use App\Models\DiningTable;
use App\Models\Order;
use Livewire\Livewire;
use Tests\TestCase;

/** Scenarios 3 & 4 from the customer's side: no account, no app. */
class PublicMenuTest extends TestCase
{
    public function test_published_menu_and_table_menu_are_public(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, '1.50', extra: ['name_en' => 'Iced milk coffee', 'name_km' => 'កាហ្វេទឹកដោះគោទឹកកក']);
        $table = $this->table($b);

        $this->get(route('menu.show', $b->slug))->assertOk()->assertSee('Iced milk coffee')->assertSee('$1.50');
        $this->get(route('menu.table', [$b->slug, $table->qr_token]))->assertOk()->assertSee($table->name);
        $this->get(route('store.show', $b->slug))->assertOk();
    }

    public function test_invalid_or_rotated_table_tokens_are_rejected(): void
    {
        [$b] = $this->makeBusiness();
        $table = $this->table($b);
        $old = $table->qr_token;
        $table->forceFill(['qr_token' => DiningTable::newToken()])->save();
        $this->get(route('menu.table', [$b->slug, $old]))->assertNotFound();
        $this->get(route('menu.table', [$b->slug, str_repeat('a', 40)]))->assertNotFound();
    }

    public function test_unpublished_menu_is_hidden_from_customers_but_previewable_by_staff(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $b->forceFill(['menu_published' => false])->save();
        $this->get(route('menu.show', $b->slug))->assertNotFound();
        $this->actingAs($owner)->get(route('menu.show', $b->slug))->assertOk()->assertSee('Preview');
    }

    public function test_suspended_business_menu_is_unavailable(): void
    {
        [$b] = $this->makeBusiness();
        $b->forceFill(['status' => 'suspended'])->save();
        $this->get(route('menu.show', $b->slug))->assertNotFound();
    }

    public function test_guest_checkout_creates_order_and_tracker_shows_it(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, '2.00');
        $this->clearTenant();

        $c = Livewire::test(Storefront::class, ['business' => $b])
            ->call('placeOrder', [['variant_id' => $v->id, 'quantity' => 2, 'unit' => 1]], ['name' => 'Guest', 'note' => 'No sugar'], 'guestkey12345');
        $order = Order::withoutGlobalScopes()->where('business_id', $b->id)->firstOrFail();
        $c->assertRedirect(route('order.track', $order->tracking_token));
        $this->assertSame(400, $order->total_minor);
        $this->assertSame('takeaway', $order->fulfillment);
        $this->assertSame('No sugar', $order->note);

        $this->get(route('order.track', $order->tracking_token))->assertOk()->assertSee($order->displayNumber());
        $this->get(route('order.track', str_repeat('x', 32)))->assertNotFound();
    }

    public function test_validation_errors_are_returned_to_the_cart_instead_of_saving(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, stock: 1);
        $this->clearTenant();
        Livewire::test(Storefront::class, ['business' => $b])
            ->call('placeOrder', [['variant_id' => $v->id, 'quantity' => 5]], [], 'guestkey99999')
            ->assertReturned(fn ($r) => str_contains($r['error'] ?? '', 'Only 1'));
        $this->assertSame(0, Order::withoutGlobalScopes()->count());
    }

    public function test_public_ordering_is_rate_limited(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, stock: 100);
        $this->clearTenant();
        $limit = config('kbi.public_order_rate_per_minute');
        for ($i = 0; $i < $limit; $i++) {
            Livewire::test(Storefront::class, ['business' => $b])->call('placeOrder', [['variant_id' => $v->id, 'quantity' => 1]], [], 'rate'.$i.'xxxxxxxx');
        }
        Livewire::test(Storefront::class, ['business' => $b])
            ->call('placeOrder', [['variant_id' => $v->id, 'quantity' => 1]], [], 'rateoverxxxxx')
            ->assertReturned(fn ($r) => str_contains($r['error'] ?? '', 'Too many'));
        $this->assertSame($limit, Order::withoutGlobalScopes()->count());
    }

    public function test_menu_defaults_to_the_business_language(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $this->product($b, $owner, extra: ['name_en' => 'Latte', 'name_km' => 'ឡាតេ']);
        $b->forceFill(['default_locale' => 'km'])->save();
        $this->get(route('menu.show', $b->slug))->assertOk()->assertSee('ឡាតេ')->assertSee('lang="km"', false);
    }
}
