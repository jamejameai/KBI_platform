<?php

namespace Tests\Feature;

use App\Models\User;
use App\Services\DebtService;
use App\Services\PaymentService;
use Tests\TestCase;

/** Every screen renders for the right people, in English and Khmer. */
class PagesTest extends TestCase
{
    public function test_public_pages_render_in_both_languages(): void
    {
        foreach (['en', 'km'] as $locale) {
            $this->withSession(['locale' => $locale]);
            foreach (['home', 'features', 'solutions', 'pricing', 'about', 'contact', 'demo', 'download', 'login', 'register', 'password.request'] as $r) {
                $this->get(route($r))->assertOk()->assertSee('lang="'.$locale.'"', false);
            }
        }
        $this->withSession(['locale' => 'km'])->get(route('home'))->assertSee('គ្រប់គ្រងអាជីវកម្មទាំងមូល');
    }

    public function test_owner_portal_screens_render_with_data(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, '2.00', '1.00', 3);
        $o = $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 1]]);
        app(PaymentService::class)->record($o, 'cash', 200, 'USD', $owner);
        $c = $b->customers()->create(['name' => 'Dara']);
        app(DebtService::class)->createManual($b, $c, 300, null, null, $owner);
        $t = $this->table($b);
        $this->clearTenant();
        $this->actingAs($owner);

        $routes = ['app.dashboard', 'app.products', 'app.products.create', 'app.inventory', 'app.pos', 'app.cash', 'app.orders', 'app.kitchen',
            'app.expenses', 'app.customers', 'app.debts', 'app.menu', 'app.tables', 'app.reports', 'app.assistant', 'app.team', 'app.settings', 'app.support'];
        foreach ($routes as $r) {
            $this->get(route($r))->assertOk();
        }
        foreach (['movements', 'receive', 'purchases', 'transfer', 'suppliers'] as $tab) {
            $this->get(route('app.inventory', ['tab' => $tab]))->assertOk();
        }
        foreach (['rate', 'payments', 'notifications', 'branches', 'plan', 'support', 'operations'] as $tab) {
            $this->get(route('app.settings', ['tab' => $tab]))->assertOk();
        }
        foreach (['categories', 'options', 'publish'] as $tab) {
            $this->get(route('app.menu', ['tab' => $tab]))->assertOk();
        }
        $this->get(route('app.products.edit', $v->product_id))->assertOk();
        $this->get(route('app.orders.show', $o))->assertOk()->assertSee($o->displayNumber());
        $this->get(route('app.orders.receipt', $o))->assertOk()->assertSee('$2.00');
        $this->get(route('app.customers.show', $c))->assertOk()->assertSee('Dara');
        $this->get(route('app.tables.qr', $t))->assertOk()->assertHeader('Content-Type', 'image/svg+xml');
        $this->get(route('app.tables.print'))->assertOk();
        $this->get(route('app.reports.export', ['period' => 'this_month']))->assertOk();
        $this->get(route('app.reports', ['period' => 'custom', 'from' => now()->subDays(3)->toDateString(), 'to' => now()->toDateString()]))->assertOk();
        $this->withSession(['locale' => 'km'])->get(route('app.dashboard'))->assertOk()->assertSee('ផ្ទាំងគ្រប់គ្រង');
    }

    public function test_appointments_module_only_exists_for_service_businesses(): void
    {
        [$salon, $owner] = $this->makeBusiness('salon');
        $this->actingAs($owner)->get(route('app.appointments'))->assertOk();
        $this->get(route('app.tables'))->assertNotFound(); // no tables for salons
        [, $cafeOwner] = $this->makeBusiness('restaurant');
        $this->actingAs($cafeOwner)->get(route('app.appointments'))->assertNotFound();
    }

    public function test_admin_screens_render(): void
    {
        [$b] = $this->makeBusiness();
        $admin = User::factory()->create();
        $admin->forceFill(['is_platform_admin' => true, 'platform_role' => 'super_admin'])->save();
        $this->actingAs($admin);
        foreach (['admin.overview', 'admin.businesses', 'admin.users', 'admin.plans', 'admin.cms', 'admin.inbox', 'admin.releases', 'admin.ai', 'admin.audit'] as $r) {
            $this->get(route($r))->assertOk();
        }
        $this->get(route('admin.businesses.show', $b->id))->assertOk();
        $this->get(route('admin.inbox', ['tab' => 'support']))->assertOk();
        $this->get(route('admin.audit', ['scope' => 'security']))->assertOk();
    }

    /** Regression: real cache stores serialize; cached Eloquent objects come back as __PHP_Incomplete_Class. */
    public function test_public_pages_survive_a_serializing_cache_store(): void
    {
        config(['cache.default' => 'database']);
        foreach (['home', 'features', 'pricing', 'about', 'demo'] as $r) {
            $this->get(route($r))->assertOk();
            $this->get(route($r))->assertOk(); // second request is served from cache
        }
        $this->get(route('home'))->assertSee('Run your whole business in one place.');
    }

    public function test_security_headers_are_sent(): void
    {
        $this->get(route('home'))->assertHeader('X-Content-Type-Options', 'nosniff')->assertHeader('X-Frame-Options', 'SAMEORIGIN');
    }
}
