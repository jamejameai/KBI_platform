<?php

namespace Database\Seeders;

use App\Enums\OrderStatus;
use App\Models\Business;
use App\Models\BusinessType;
use App\Models\Membership;
use App\Models\Plan;
use App\Models\User;
use App\Services\BusinessRegistrar;
use App\Services\DebtService;
use App\Services\ExchangeRateService;
use App\Services\ExpenseService;
use App\Services\InventoryService;
use App\Services\OrderService;
use App\Services\PaymentService;
use App\Services\ProductService;
use App\Support\CurrentBusiness;
use App\Support\Money;
use Illuminate\Database\Seeder;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Auth;
use Illuminate\Validation\ValidationException;
use RuntimeException;

/**
 * DEVELOPMENT / DEMO DATA ONLY. Refuses to run in production.
 *
 * Creates the sample café "ហាងកាហ្វេ និងចាប់ហួយ សុខា" (flagged is_demo) and
 * three weeks of history generated through the real services, so every
 * number on its dashboard comes from the same code paths as real data.
 */
class DemoSeeder extends Seeder
{
    public function run(): void
    {
        if (app()->isProduction()) {
            throw new RuntimeException('DemoSeeder must never run in production.');
        }
        if (Business::query()->where('is_demo', true)->where('slug', 'sokha-cafe')->exists()) {
            $this->command?->warn('Demo business already exists — skipping.');

            return;
        }
        $password = env('KBI_DEMO_PASSWORD', 'demo-password-123');
        mt_srand(20261117);

        $owner = User::query()->create(['name' => 'Sokha Chan', 'email' => 'owner@demo.kbi.test', 'password' => $password, 'locale' => 'km']);
        $owner->forceFill(['email_verified_at' => now()])->save();
        $cashier = User::query()->create(['name' => 'Dara Pich', 'email' => 'cashier@demo.kbi.test', 'password' => $password, 'locale' => 'km']);
        $kitchen = User::query()->create(['name' => 'Srey Leak', 'email' => 'kitchen@demo.kbi.test', 'password' => $password, 'locale' => 'km']);

        $start = now()->subDays(21)->setTime(7, 0);
        Carbon::setTestNow($start);
        $b = app(BusinessRegistrar::class)->create($owner, [
            'name' => 'Sokha Coffee & Chap Huoy', 'name_km' => 'ហាងកាហ្វេ និងចាប់ហួយ សុខា', 'slug' => 'sokha-cafe',
            'business_type_id' => BusinessType::query()->where('key', 'restaurant')->value('id'),
            'phone' => '012 345 678', 'address' => 'St. 63, Boeng Keng Kang, Phnom Penh', 'is_demo' => true,
            'plan_id' => Plan::query()->where('slug', 'professional')->value('id'),
        ]);
        $b->forceFill(['description' => 'Khmer coffee, milk tea and num pang since 2019. (Demo business)',
            'description_km' => 'កាហ្វេខ្មែរ តែទឹកដោះគោ និងនំបុ័ង តាំងពីឆ្នាំ២០១៩។ (អាជីវកម្មគំរូ)',
            'menu_published' => true, 'qr_ordering_enabled' => true, 'online_ordering_enabled' => true, 'delivery_enabled' => true,
            'payment_methods' => ['cash', 'bank_transfer'], 'default_locale' => 'km',
            'business_hours' => collect(['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'])->mapWithKeys(fn ($d) => [$d => ['open' => '06:30', 'close' => '21:00', 'closed' => false]])->all()])->save();

        Auth::login($owner);
        app(CurrentBusiness::class)->set($b, $b->memberships()->first());
        app(ExchangeRateService::class)->set($b, '4100', $owner);

        $riverside = $b->branches()->create(['name' => 'Riverside', 'address' => 'Sisowath Quay', 'is_main' => false, 'is_active' => true]);
        $main = $b->branches()->where('is_main', true)->first();
        foreach ([[$cashier, 'cashier'], [$kitchen, 'kitchen']] as [$u, $role]) {
            $m = new Membership(['role' => $role, 'status' => 'active', 'joined_at' => now()]);
            $m->business_id = $b->id;
            $m->user_id = $u->id;
            $m->save();
        }

        // Catalogue
        $cats = [];
        foreach ([['Coffee', 'កាហ្វេ'], ['Tea', 'តែ'], ['Food', 'អាហារ'], ['Dessert', 'បង្អែម']] as $i => [$en, $km]) {
            $cats[$en] = $b->categories()->create(['name_en' => $en, 'name_km' => $km, 'sort' => $i, 'show_on_menu' => true])->id;
        }
        $mk = fn ($en, $km, $min, $max, $opts) => tap($b->modifierGroups()->create(['name_en' => $en, 'name_km' => $km, 'min_select' => $min, 'max_select' => $max]),
            fn ($g) => collect($opts)->each(fn ($o, $i) => $g->options()->create(['business_id' => $b->id, 'name_en' => $o[0], 'name_km' => $o[1],
                'price_delta_minor' => $o[2], 'is_default' => $o[3] ?? false, 'is_available' => true, 'sort' => $i])));
        $size = $mk('Size', 'ទំហំ', 1, 1, [['Small', 'តូច', 0, true], ['Medium', 'មធ្យម', 25], ['Large', 'ធំ', 50]]);
        $sugar = $mk('Sugar', 'ស្ករ', 1, 1, [['0%', '០%', 0], ['50%', '៥០%', 0], ['100%', '១០០%', 0, true]]);
        $ice = $mk('Ice', 'ទឹកកក', 1, 1, [['Normal ice', 'ទឹកកកធម្មតា', 0, true], ['Less ice', 'ទឹកកកតិច', 0], ['No ice', 'គ្មានទឹកកក', 0]]);
        $addons = $mk('Add-ons', 'បន្ថែម', 0, 2, [['Extra espresso shot', 'កាហ្វេបន្ថែម', 50], ['Extra milk', 'ទឹកដោះគោបន្ថែម', 25], ['Grass jelly', 'ចាហួយ', 25]]);

        $products = app(ProductService::class);
        $img = fn ($f) => is_file($p = database_path("seeders/assets/$f")) ? new UploadedFile($p, $f, 'image/jpeg', null, true) : null;
        $catalog = [
            ['Iced milk coffee', 'កាហ្វេទឹកដោះគោទឹកកក', 'Coffee', '1.50', '0.55', 'menu_iced_milk_coffee.jpg', [$size, $sugar, $ice, $addons], 'Khmer coffee with condensed milk', 'កាហ្វេខ្មែរ ជាមួយទឹកដោះគោខាប់'],
            ['Black coffee', 'កាហ្វេខ្មៅ', 'Coffee', '1.25', '0.35', 'menu_black_coffee.jpg', [$size, $sugar, $ice], 'Strong Mondulkiri robusta', 'កាហ្វេរ៉ូប៊ុស្តាមណ្ឌលគិរី'],
            ['Latte', 'ឡាតេ', 'Coffee', '2.25', '0.80', 'menu_latte.jpg', [$size, $sugar, $addons], null, null],
            ['Green milk tea', 'តែបៃតងទឹកដោះគោ', 'Tea', '1.75', '0.55', 'menu_green_milk_tea.jpg', [$size, $sugar, $ice, $addons], null, null],
            ['Lemon tea', 'តែក្រូចឆ្មា', 'Tea', '1.25', '0.35', 'menu_lemon_tea.jpg', [$size, $sugar, $ice], null, null],
            ['Num pang', 'នំបុ័ងសាច់', 'Food', '2.50', '1.20', 'menu_num_pang.jpg', [], 'Baguette with pork, pickles and chili', 'នំបុ័ងបារាំង សាច់ ត្រសក់ជ្រក់ និងម្ទេស'],
            ['Bai sach chrouk', 'បាយសាច់ជ្រូក', 'Food', '3.00', '1.40', 'menu_bai_sach_chrouk.jpg', [], 'Grilled pork with broken rice', 'សាច់ជ្រូកអាំងជាមួយបាយ'],
            ['Chap huoy', 'ចាហួយ', 'Dessert', '1.00', '0.30', null, [], 'Coconut grass jelly', 'ចាហួយដូង'],
        ];
        $variants = [];
        foreach ($catalog as $i => [$en, $km, $cat, $price, $cost, $file, $groups, $den, $dkm]) {
            $p = $products->save($b, null, ['name_en' => $en, 'name_km' => $km, 'description_en' => $den, 'description_km' => $dkm,
                'product_category_id' => $cats[$cat], 'type' => 'goods', 'is_available' => true, 'show_on_menu' => true, 'track_stock' => $cat === 'Food' || $cat === 'Dessert',
                'sort' => $i, 'modifier_group_ids' => array_map(fn ($g) => $g->id, $groups),
                'variants' => [['price' => $price, 'cost' => $cost, 'sku' => 'SK-'.str_pad((string) ($i + 1), 3, '0', STR_PAD_LEFT),
                    'low_stock_threshold' => 15, 'initial_stock' => 60]]], $owner, $file ? $img($file) : null);
            $variants[$en] = ['v' => $p->variants->first(), 'groups' => $groups, 'track' => $p->track_stock];
        }
        // Retail-style stock items sold at the counter
        foreach ([['Condensed milk (can)', 'ទឹកដោះគោខាប់', '1.20', '0.90', 12], ['Bottled water', 'ទឹកសុទ្ធ', '0.50', '0.20', 30]] as $i => [$en, $km, $price, $cost, $th]) {
            $p = $products->save($b, null, ['name_en' => $en, 'name_km' => $km, 'type' => 'goods', 'is_available' => true, 'show_on_menu' => false, 'track_stock' => true,
                'variants' => [['price' => $price, 'cost' => $cost, 'barcode' => '88400000000'.($i + 1), 'low_stock_threshold' => $th, 'initial_stock' => $th + 6]]], $owner);
            $variants[$en] = ['v' => $p->variants->first(), 'groups' => [], 'track' => true];
        }

        foreach (range(1, 8) as $n) {
            $b->tables()->create(['name' => 'T'.$n, 'seats' => $n <= 4 ? 2 : 4, 'branch_id' => $main->id, 'is_active' => true]);
        }
        $b->tables()->create(['name' => 'R1', 'seats' => 4, 'branch_id' => $riverside->id, 'is_active' => true]);

        $supplier = $b->suppliers()->create(['name' => 'Mekong Fresh Supply', 'contact_person' => 'Vanna', 'phone' => '097 111 2222']);
        $customers = collect([['Dara', '011 222 333'], ['Srey Pov', '012 888 999'], ['Chenda', '015 456 789'], ['Bopha', '016 101 202'], ['Rithy', '017 303 404'], ['Kosal', '010 505 606']])
            ->map(fn ($c) => $b->customers()->create(['name' => $c[0], 'phone' => $c[1]]));

        // Three weeks of activity via the real services.
        $orders = app(OrderService::class);
        $payments = app(PaymentService::class);
        $expenses = app(ExpenseService::class);
        $inventory = app(InventoryService::class);
        $debts = app(DebtService::class);
        $menuItems = array_slice(array_keys($variants), 0, 8);
        $expenseCats = $b->expenseCategories()->pluck('id', 'name_en');

        for ($day = 21; $day >= 0; $day--) {
            Carbon::setTestNow(); // back to the real clock, then step to the simulated day
            Carbon::setTestNow(Carbon::now()->subDays($day)->setTime(7, 0));
            $count = $day === 0 ? 9 : mt_rand(14, 26);
            for ($k = 0; $k < $count; $k++) {
                Carbon::setTestNow(Carbon::now()->setTime(7 + intdiv($k * 13, $count), mt_rand(0, 59)));
                $lines = [];
                foreach ((array) array_rand(array_flip($menuItems), mt_rand(1, 3)) as $name) {
                    $mods = [];
                    foreach ($variants[$name]['groups'] as $g) {
                        if ($g->min_select > 0) {
                            $mods[] = $g->options->random()->id;
                        }
                    }
                    $lines[] = ['variant_id' => $variants[$name]['v']->id, 'quantity' => mt_rand(1, 2), 'modifiers' => $mods];
                }
                $channel = mt_rand(1, 10) <= 6 ? 'pos' : 'qr';
                $branchId = mt_rand(1, 10) <= 8 ? $main->id : $riverside->id;
                try {
                    if ($channel === 'pos') {
                        $o = $orders->place($b, ['items' => $lines, 'branch_id' => $branchId], 'pos', $cashier, null, OrderStatus::Completed);
                        if (mt_rand(1, 25) === 1) {
                            $debts->createFromOrder($o, $customers->random(), now()->addDays(7)->toDateString(), $cashier);
                        } else {
                            $payments->record($o, mt_rand(1, 5) === 1 ? 'bank_transfer' : 'cash', $o->total_minor, 'USD', $cashier, mt_rand(1, 5) === 1 ? 'FT'.mt_rand(100000, 999999) : null);
                        }
                    } else {
                        $table = $b->tables()->where('branch_id', $main->id)->inRandomOrder()->first();
                        $o = $orders->place($b, ['items' => $lines, 'idempotency_key' => 'demo'.$day.'x'.$k.'x'.mt_rand(1000, 9999)], 'qr', null, $table);
                        if ($day > 0 || $k < $count - 3) {
                            foreach ([OrderStatus::Accepted, OrderStatus::Preparing, OrderStatus::Ready, OrderStatus::Completed] as $s) {
                                $orders->transition($o, $s, $kitchen);
                            }
                            $inRiel = mt_rand(1, 3) === 1;
                            $payments->record($o->fresh(), 'cash', $inRiel ? Money::convert($o->total_minor, 'USD', 'KHR', $b->currentRate()) : $o->total_minor,
                                $inRiel ? 'KHR' : 'USD', $cashier);
                        }
                    }
                } catch (ValidationException) {
                    // sold out of a tracked item — exactly what a real shop would see; restock below
                }
            }
            // Daily expenses and a restock twice a week
            $expenses->record($b, ['amount' => (string) mt_rand(8, 22), 'currency' => 'USD', 'spent_on' => now()->toDateString(),
                'expense_category_id' => $expenseCats['Ingredients & stock'] ?? null, 'description' => 'Milk, ice and sugar', 'paid_from_cash_drawer' => true], $owner);
            if ($day % 7 === 0) {
                $expenses->record($b, ['amount' => (string) mt_rand(110000, 130000), 'currency' => 'KHR', 'spent_on' => now()->toDateString(),
                    'expense_category_id' => $expenseCats['Utilities'] ?? null, 'description' => 'Electricity (EDC)'], $owner);
            }
            if ($day % 3 === 0) {
                $inventory->receivePurchase($b, ['branch_id' => $main->id, 'supplier_id' => $supplier->id, 'currency' => 'USD', 'reference' => 'INV-'.(1000 + $day), 'paid' => true,
                    'items' => [['variant_id' => $variants['Num pang']['v']->id, 'quantity' => 40, 'unit_cost_minor' => 120],
                        ['variant_id' => $variants['Bai sach chrouk']['v']->id, 'quantity' => 30, 'unit_cost_minor' => 140],
                        ['variant_id' => $variants['Chap huoy']['v']->id, 'quantity' => 40, 'unit_cost_minor' => 30]]], $owner);
            }
        }
        Carbon::setTestNow();
        // The demo runs on an active paid period (its trial would have lapsed during the simulated weeks).
        $b->subscriptions()->latest('id')->first()?->forceFill(['status' => 'active', 'trial_ends_at' => null,
            'current_period_start' => now()->subDays(21), 'current_period_end' => now()->addMonth()])->save();
        // A few live orders so the kitchen display and order queue have something to act on.
        foreach ([['Iced milk coffee', 2, 'Less sweet please'], ['Num pang', 1, null], ['Green milk tea', 3, null]] as $i => [$n, $q, $note]) {
            $mods = collect($variants[$n]['groups'])->filter(fn ($g) => $g->min_select > 0)
                ->map(fn ($g) => ($g->options->firstWhere('is_default', true) ?? $g->options->first())->id)->values()->all();
            $o = $orders->place($b, ['items' => [['variant_id' => $variants[$n]['v']->id, 'quantity' => $q, 'modifiers' => $mods, 'note' => $note]],
                'idempotency_key' => 'demo-open-'.$i], 'qr', null, $b->tables()->where('name', 'T'.($i + 2))->first());
            if ($i === 1) {
                $orders->transition($o, OrderStatus::Accepted, $kitchen);
            }
        }
        $expenses->record($b, ['amount' => '350', 'currency' => 'USD', 'spent_on' => now()->startOfMonth()->toDateString(),
            'expense_category_id' => $expenseCats['Rent'] ?? null, 'description' => 'Shop rent'], $owner);
        $debts->createManual($b, $customers[0], 3200, now()->subDays(3)->toDateString(), 'Unpaid from last month', $owner);
        $debts->createManual($b, $customers[1], 1750, now()->addDays(10)->toDateString(), null, $owner);

        // A second, unrelated demo business — used to show tenant isolation.
        Carbon::setTestNow();
        $other = User::query()->create(['name' => 'Vicheka Mart', 'email' => 'owner@mart.kbi.test', 'password' => $password]);
        app(CurrentBusiness::class)->clear();
        $mart = app(BusinessRegistrar::class)->create($other, ['name' => 'Vicheka Mini Mart', 'name_km' => 'វិចិកា មីនីម៉ាត', 'slug' => 'vicheka-mart',
            'business_type_id' => BusinessType::query()->where('key', 'grocery')->value('id'), 'is_demo' => true]);
        app(CurrentBusiness::class)->set($mart, $mart->memberships()->first());
        Auth::login($other);
        $products->save($mart, null, ['name_en' => 'Rice 5kg', 'name_km' => 'អង្ករ ៥គីឡូ', 'type' => 'goods', 'is_available' => true, 'track_stock' => true,
            'variants' => [['price' => '6.50', 'cost' => '5.10', 'barcode' => '8850000000011', 'low_stock_threshold' => 5, 'initial_stock' => 25]]], $other);

        app(CurrentBusiness::class)->clear();
        Auth::logout();

        $this->command?->info('Demo data ready (development only):');
        $this->command?->line('  Owner    owner@demo.kbi.test');
        $this->command?->line('  Cashier  cashier@demo.kbi.test');
        $this->command?->line('  Kitchen  kitchen@demo.kbi.test');
        $this->command?->line('  Other business owner  owner@mart.kbi.test');
        $this->command?->line('  Password: value of KBI_DEMO_PASSWORD (default "demo-password-123")');
        $this->command?->line('  Menu: /m/sokha-cafe   Store: /store/sokha-cafe');
    }
}
