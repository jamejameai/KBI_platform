<?php

namespace Tests\Feature;

use App\Models\Announcement;
use App\Models\BusinessType;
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
        $this->get(route('app.reports.export', ['period' => 'last_90_days']))->assertOk();
        $this->get(route('app.reports', ['period' => 'custom', 'from' => now()->subDays(3)->toDateString(), 'to' => now()->toDateString()]))->assertOk();

        // Upgraded owner dashboard: period filters, smooth line analyst chart, scalable/collapsible sidebar, bold stroke icons.
        foreach (['today', 'this_week', 'this_month', 'last_30_days', 'last_90_days', 'this_year'] as $p) {
            $this->get(route('app.dashboard', ['period' => $p]))->assertOk()
                ->assertSee('x-data="kbiPortalSidebar"', false)
                ->assertSee('portal-sidebar-resizer', false)
                ->assertSee('x-data="kbiPortalChart"', false)
                ->assertSee('stroke-width="2.4"', false)
                ->assertSee('Money sources');
        }
        $this->get(route('app.dashboard', ['period' => 'custom', 'from' => now()->subDays(5)->toDateString(), 'to' => now()->toDateString()]))->assertOk();
        $this->withSession(['locale' => 'km'])->get(route('app.dashboard'))->assertOk()->assertSee('ផ្ទាំងគ្រប់គ្រង')->assertSee('ការវិភាគចំណូល');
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

    /** The 3D hero: canvas host, still-image fallback (also without JavaScript), word-by-word headline and drag hint. */
    public function test_home_hero_has_3d_stage_poster_fallback_and_hint(): void
    {
        $this->get(route('home'))->assertOk()
            ->assertSee('x-data="kbiAngkor"', false)->assertSee('x-ref="stage"', false)->assertSee('x-ref="ctas"', false)
            ->assertSee('images/hero/angkor-wide.webp', false)->assertSee('images/hero/angkor-tall.webp', false)
            ->assertSee('<noscript>', false)->assertSee('hero--under-nav', false)
            ->assertSee('class="hero-word"', false)->assertSee('Drag to look around')
            ->assertSee('<p class="hero-hint" x-ref="hint" aria-hidden="true"><svg', false)
            ->assertSee('Run your whole business in one place.')
            ->assertDontSee('ak-rise', false);
        $this->withSession(['locale' => 'km'])->get(route('home'))->assertSee('អូសដើម្បីមើលជុំវិញ');
        $this->assertFileExists(public_path('images/hero/angkor-wide.webp'));
        $this->assertFileExists(public_path('images/hero/angkor-tall.webp'));
    }

    /** With an announcement bar on top, the hero must not slide up under it. */
    public function test_home_hero_stays_below_the_announcement_bar(): void
    {
        Announcement::create(['title_en' => 'Maintenance tonight', 'audience' => 'public', 'is_published' => true]);
        $this->get(route('home'))->assertSee('Maintenance tonight')
            ->assertSee('x-data="kbiAngkor"', false)->assertDontSee('hero--under-nav', false);
    }

    /** The scroll-driven "See it work" section replaces the pinned film and renders all four steps in English and Khmer. */
    public function test_home_see_it_work_section_replaces_film_in_both_languages(): void
    {
        $this->get(route('home'))->assertOk()
            ->assertSee('id="see-it-work"', false)
            ->assertSee('href="#see-it-work"', false)
            ->assertDontSee('id="film"', false)
            ->assertDontSee('x-data="kbiFilm"', false)
            ->assertDontSee('href="#film"', false)
            ->assertSee('See it work')
            ->assertSee('One order. Every part of your business.')
            ->assertSee('Customers order right from the table.')
            ->assertSee('The kitchen sees it instantly.')
            ->assertSee('Sales, stock and profit update on their own.')
            ->assertSee('Ask your business a question.');

        $this->withSession(['locale' => 'km'])->get(route('home'))->assertOk()
            ->assertSee('id="see-it-work"', false)
            ->assertSee('មើលវាដំណើរការ')
            ->assertSee('ការកុម្ម៉ង់មួយ ភ្ជាប់គ្រប់ផ្នែកនៃអាជីវកម្មរបស់អ្នក។')
            ->assertSee('អតិថិជនកុម្ម៉ង់ដោយផ្ទាល់ពីតុ។')
            ->assertSee('ផ្ទះបាយឃើញភ្លាមៗ។')
            ->assertSee('ការលក់ ស្តុក និងចំណេញ ធ្វើបច្ចុប្បន្នភាពដោយស្វ័យប្រវត្តិ។')
            ->assertSee('សួរសំណួរអំពីអាជីវកម្មរបស់អ្នក។');
    }

    /** JJ · ជេជេ has his own section; the hero pill leads to him and "Try it" no longer repeats the AI chat. */
    public function test_home_has_the_jj_section(): void
    {
        $this->get(route('home'))->assertOk()
            ->assertSee('id="ask-jj"', false)
            ->assertSee('x-data="kbiJJ"', false)
            ->assertSee('Ask JJ about your business.')
            ->assertSee('In Khmer or English. It answers from the shop’s own records.')
            ->assertSee('ជេជេ')
            ->assertSee('href="#ask-jj"', false)
            ->assertSee('id="demo-tab-ledger" data-tab="ledger" aria-controls="demo-panel-ledger" aria-selected="true"', false)
            ->assertDontSee("tab = 'ai'", false)
            ->assertDontSee('data-tab="ai"', false)
            ->assertSeeInOrder(['id="ask-jj"', 'id="demo"'], false);

        $this->withSession(['locale' => 'km'])->get(route('home'))->assertOk()
            ->assertSee('សួរជេជេអំពីអាជីវកម្មរបស់អ្នក។');

        $this->get(route('demo'))->assertOk()->assertSee('x-data="kbiJJ"', false);
    }

    /** "All solutions" opens an in-page panel of every business type and the tools KBI switches on — no trip to another page. */
    public function test_home_solutions_open_in_page_with_every_business_type(): void
    {
        $types = BusinessType::orderBy('sort')->get();
        $res = $this->get(route('home'))->assertOk()
            ->assertSee('x-data="kbiSolutions"', false)
            ->assertSee('aria-controls="all-solutions"', false)
            ->assertSee('aria-expanded="false"', false)
            ->assertSee('id="all-solutions"', false)
            ->assertDontSee('href="'.route('solutions').'" class="font-semibold', false)
            ->assertSee('KBI turns on')
            ->assertSee('Barcode scanning')
            ->assertSee('href="'.route('register', ['type' => $types->first()->key]).'"', false);
        foreach ($types as $type) {
            $res->assertSee($type->name_en)->assertSee('data-key="'.$type->key.'"', false);
        }

        $this->withSession(['locale' => 'km'])->get(route('home'))->assertOk()
            ->assertSee($types->first()->name_km)
            ->assertSee('ការស្កេនបាកូដ');
    }

    /** "Try it": three hands-on demos; the dashboard pops up from its preview card with a revenue line and clean money details. */
    public function test_home_try_it_has_three_demos_and_a_dashboard_pop_up(): void
    {
        $this->get(route('home'))->assertOk()
            ->assertSee('x-data="kbiTryIt"', false)
            ->assertSeeInOrder(['id="demo-tab-ledger"', 'id="demo-tab-menu"', 'id="demo-tab-dash"'], false)
            ->assertSee('x-data="kbiLedger"', false)->assertSee('x-data="kbiMenu"', false)->assertSee('x-data="kbiDashboard"', false)
            ->assertSee('<dialog class="dash-dialog" id="dash-dialog" aria-labelledby="dash-title"', false)
            ->assertSee('aria-haspopup="dialog" aria-controls="dash-dialog"', false)
            ->assertSee('Open dashboard')
            ->assertSee('Revenue per day')
            ->assertSee('$5,240.25')   // last 30 days, as resources/js/demo/dashboard.js
            ->assertSee('$2,265.65')   // net profit (est.), last 30 days
            ->assertSee('Send to kitchen')
            ->assertDontSee("x-data=\"{ tab: 'ledger' }\"", false);

        $this->withSession(['locale' => 'km'])->get(route('home'))->assertOk()
            ->assertSee('បើកផ្ទាំងគ្រប់គ្រង')
            ->assertSee('ផ្ញើទៅផ្ទះបាយ');
    }

    /** The closing call to action shows KBI's goal: the tools a shop juggles today gather into one place. */
    public function test_home_cta_shows_scattered_tools_gathering_into_kbi(): void
    {
        $this->get(route('home'))->assertOk()
            ->assertSee('class="cta-stage" aria-hidden="true"', false)
            ->assertSeeInOrder(['Paper ledger', 'Cash box', 'Paper receipts', 'Spreadsheets', 'Phone orders', 'Stock counts'])
            ->assertSee('Your business, finally in one place.')
            ->assertSee('href="'.route('register').'"', false);

        $this->withSession(['locale' => 'km'])->get(route('home'))->assertOk()->assertSee('សៀវភៅកត់ត្រា');
    }
}
