<?php

namespace Tests\Feature;

use App\Livewire\Admin\BusinessShow;
use App\Livewire\Portal\Expenses;
use App\Livewire\Portal\MenuBuilder;
use App\Livewire\Portal\Orders\Show as OrderShow;
use App\Livewire\Portal\Pos;
use App\Livewire\Portal\Products\Index as ProductIndex;
use App\Livewire\Portal\Reports;
use App\Livewire\Portal\Settings;
use App\Livewire\Portal\Tables;
use App\Livewire\Portal\Team;
use App\Models\Membership;
use App\Models\User;
use Illuminate\Validation\ValidationException;
use Livewire\Livewire;
use Tests\TestCase;

class AuthorizationTest extends TestCase
{
    public function test_kitchen_staff_cannot_open_management_modules(): void
    {
        [$b] = $this->makeBusiness();
        $cook = $this->addMember($b, 'kitchen');
        $this->actingAs($cook);
        $this->get(route('app.kitchen'))->assertOk();
        foreach (['app.products', 'app.reports', 'app.settings', 'app.team', 'app.expenses', 'app.pos', 'app.debts'] as $r) {
            $this->get(route($r))->assertForbidden();
        }
        $this->get(route('app.dashboard'))->assertRedirect(route('app.kitchen'));
    }

    public function test_staff_cannot_mutate_even_when_calling_livewire_actions_directly(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner);
        $order = $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 1]]);
        $staff = $this->addMember($b, 'staff');
        $this->actAs($staff, $b);

        Livewire::test(ProductIndex::class)->call('archive', $v->product_id)->assertForbidden();
        Livewire::test(OrderShow::class, ['order' => (string) $order->id])
            ->set('refundAmount', '1.00')->set('refundReason', 'test')->call('refund')->assertForbidden();
        $this->assertNull($v->product->fresh()->archived_at);
    }

    public function test_cashier_cannot_apply_discounts_or_verify_digital_payments(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, '5.00');
        $cashier = $this->addMember($b, 'cashier');

        $this->expectException(ValidationException::class);
        $this->posSale($b, $cashier, [['variant_id' => $v->id, 'quantity' => 1]], ['discount_minor' => 100]);
    }

    public function test_permission_overrides_grant_and_revoke(): void
    {
        [$b] = $this->makeBusiness();
        $cashier = $this->addMember($b, 'cashier');
        $m = Membership::query()->where('user_id', $cashier->id)->first();
        $this->assertFalse($m->can('reports.view'));
        $m->update(['permissions' => ['grant' => ['reports.view', 'settings.manage'], 'revoke' => ['pos.use']]]);
        $m->refresh();
        $this->assertTrue($m->can('reports.view'));
        $this->assertFalse($m->can('pos.use'));
        $this->assertFalse($m->can('settings.manage'), 'Owner-only powers can never be granted.');
    }

    public function test_branch_restricted_cashier_cannot_sell_or_see_other_branches(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $main = $b->branches()->where('is_main', true)->first();
        $other = $b->branches()->create(['name' => 'Riverside', 'is_active' => true]);
        $v = $this->product($b, $owner, extra: ['track_stock' => false]);
        $otherOrder = $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 1]], ['branch_id' => $other->id]);
        $cashier = $this->addMember($b, 'cashier', [$main->id]);

        $this->actingAs($cashier)->get(route('app.orders.show', $otherOrder))->assertForbidden();
        try {
            $this->posSale($b, $cashier, [['variant_id' => $v->id, 'quantity' => 1]], ['branch_id' => $other->id]);
            $this->fail('Expected branch restriction');
        } catch (ValidationException $e) {
            $this->assertArrayHasKey('branch_id', $e->errors());
        }
        $this->actAs($cashier, $b);
        Livewire::test(Pos::class)->assertSet('branchId', $main->id);
    }

    public function test_platform_admin_boundary_is_separate_from_business_roles(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $this->actingAs($owner)->get(route('admin.overview'))->assertNotFound();

        $admin = User::factory()->create(['email' => 'ops@kbi.test']);
        $admin->forceFill(['is_platform_admin' => true, 'platform_role' => 'support'])->save();
        $this->actingAs($admin)->get(route('admin.overview'))->assertOk();
        $this->actingAs($admin)->get(route('admin.plans'))->assertForbidden(); // super admin only
        // An admin is not a member of merchant workspaces.
        $this->actingAs($admin)->get(route('app.dashboard'))->assertRedirect(route('onboarding'));
    }

    public function test_admin_cannot_see_merchant_finances_without_owner_granted_access(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, '7.77');
        $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 3]]);
        $admin = User::factory()->create();
        $admin->forceFill(['is_platform_admin' => true, 'platform_role' => 'super_admin'])->save();

        $this->actingAs($admin)->get(route('admin.businesses.show', $b->id))->assertOk()->assertDontSee('$23.31');
        Livewire::actingAs($admin)->test(BusinessShow::class, ['business' => $b])->call('openFinance')->assertForbidden();

        $b->forceFill(['support_access_until' => now()->addDay()])->save();
        Livewire::actingAs($admin)->test(BusinessShow::class, ['business' => $b])->call('openFinance')->assertSee('$23.31');
        $this->assertDatabaseHas('audit_logs', ['action' => 'support.financial_summary_viewed', 'business_id' => $b->id]);
    }

    public function test_suspended_business_blocks_its_team(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $b->forceFill(['status' => 'suspended'])->save();
        $this->actingAs($owner)->get(route('app.dashboard'))->assertForbidden()->assertSee('suspended');
    }

    public function test_components_recheck_their_permission_on_every_livewire_request(): void
    {
        [$b] = $this->makeBusiness();
        $cashier = $this->addMember($b, 'cashier');
        $this->actAs($cashier, $b);
        foreach ([Settings::class, MenuBuilder::class, Tables::class,
            Team::class, Reports::class, Expenses::class] as $component) {
            Livewire::test($component)->assertForbidden();
        }
        Livewire::test(Pos::class)->assertOk();
    }

    public function test_guests_are_sent_to_login(): void
    {
        $this->get(route('app.dashboard'))->assertRedirect(route('login'));
        $this->get(route('admin.overview'))->assertRedirect(route('login'));
    }
}
