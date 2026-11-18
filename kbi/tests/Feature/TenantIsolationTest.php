<?php

namespace Tests\Feature;

use App\Livewire\Portal\Orders\Show as OrderShow;
use App\Livewire\Portal\Products\Index as ProductIndex;
use App\Models\Customer;
use App\Models\Expense;
use App\Models\Order;
use App\Models\Product;
use App\Services\Ai\LiveBusinessData;
use App\Services\ExpenseService;
use App\Services\InventoryService;
use App\Services\ReportService;
use App\Support\CurrentBusiness;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Broadcast;
use Illuminate\Support\Facades\Storage;
use Livewire\Livewire;
use Tests\TestCase;

/** Scenario 7: Business A must never reach Business B's data — at any layer. */
class TenantIsolationTest extends TestCase
{
    private array $a;

    private array $b;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('local');
        [$bizA, $ownerA] = $this->makeBusiness();
        [$bizB, $ownerB] = $this->makeBusiness();
        $vB = $this->product($bizB, $ownerB, '3.00');
        $orderB = $this->posSale($bizB, $ownerB, [['variant_id' => $vB->id, 'quantity' => 1]]);
        $custB = $bizB->customers()->create(['name' => 'Secret customer']);
        $expB = app(CurrentBusiness::class)->runAs($bizB, fn () => app(ExpenseService::class)->record($bizB,
            ['amount' => '10', 'currency' => 'USD', 'spent_on' => now()->toDateString()], $ownerB, UploadedFile::fake()->image('r.jpg')));
        $tableB = $this->table($bizB);
        $this->a = compact('bizA', 'ownerA');
        $this->b = compact('bizB', 'ownerB', 'vB', 'orderB', 'custB', 'expB', 'tableB');
        $this->clearTenant();
    }

    public function test_http_routes_return_404_for_another_businesses_records(): void
    {
        $this->actingAs($this->a['ownerA']);
        $this->get(route('app.products.edit', $this->b['vB']->product_id))->assertNotFound();
        $this->get(route('app.orders.show', $this->b['orderB']))->assertNotFound();
        $this->get(route('app.orders.receipt', $this->b['orderB']))->assertNotFound();
        $this->get(route('app.customers.show', $this->b['custB']))->assertNotFound();
        $this->get(route('app.expenses.receipt', $this->b['expB']))->assertNotFound();
        $this->get(route('app.tables.qr', $this->b['tableB']))->assertNotFound();
    }

    public function test_session_cannot_be_pointed_at_a_business_the_user_does_not_belong_to(): void
    {
        $this->actingAs($this->a['ownerA'])->withSession(['business_id' => $this->b['bizB']->id])
            ->get(route('app.dashboard'))->assertOk()->assertSee($this->a['bizA']->name)->assertDontSee($this->b['bizB']->name);
        $this->actingAs($this->a['ownerA'])->post(route('app.switch', $this->b['bizB']->slug))->assertNotFound();
    }

    public function test_global_scope_hides_foreign_rows_and_blocks_cross_tenant_writes(): void
    {
        app(CurrentBusiness::class)->set($this->a['bizA']);
        $this->assertNull(Product::query()->find($this->b['vB']->product_id));
        $this->assertNull(Order::query()->find($this->b['orderB']->id));
        $this->assertNull(Customer::query()->find($this->b['custB']->id));
        $this->assertSame(0, Expense::query()->count());

        $this->expectException(\LogicException::class);
        $c = new Customer(['name' => 'x']);
        $c->business_id = $this->b['bizB']->id;
        $c->save();
    }

    public function test_livewire_actions_cannot_target_foreign_ids(): void
    {
        $this->actAs($this->a['ownerA'], $this->a['bizA']);
        // Over HTTP these surface as 404; under Livewire::test the ModelNotFoundException is thrown directly.
        foreach ([fn () => Livewire::test(ProductIndex::class)->call('archive', $this->b['vB']->product_id),
            fn () => Livewire::test(OrderShow::class, ['order' => (string) $this->b['orderB']->id])] as $attempt) {
            try {
                $attempt();
                $this->fail('Foreign record was reachable');
            } catch (ModelNotFoundException) {
                $this->assertTrue(true);
            }
        }
        $this->clearTenant();
        $this->assertNull(Product::withoutGlobalScopes()->find($this->b['vB']->product_id)->archived_at);
    }

    public function test_listing_screens_only_show_own_rows(): void
    {
        $this->actingAs($this->a['ownerA']);
        $this->get(route('app.customers'))->assertOk()->assertDontSee('Secret customer');
        $this->get(route('app.orders', ['status' => 'all']))->assertOk()->assertDontSee($this->b['orderB']->displayNumber().'</a>', false);
    }

    public function test_realtime_channel_authorisation_is_per_business(): void
    {
        $cb = Broadcast::getChannels()['business.{businessId}.orders'] ?? null;
        $this->assertNotNull($cb);
        $this->assertTrue((bool) $cb($this->b['ownerB'], $this->b['bizB']->id));
        $this->assertFalse((bool) $cb($this->a['ownerA'], $this->b['bizB']->id));
    }

    public function test_ai_data_source_only_reads_the_current_business(): void
    {
        $data = new LiveBusinessData($this->a['bizA'], null, app(ReportService::class), app(InventoryService::class));
        $sales = $data->salesSummary('today');
        $this->assertTrue($sales['no_data'] ?? false, 'Business A has no sales; B’s sale must not leak in.');
        $this->assertSame([], $data->recentOrders(10));
    }
}
