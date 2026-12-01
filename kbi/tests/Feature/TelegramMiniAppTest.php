<?php

namespace Tests\Feature;

use App\Livewire\Portal\TelegramMiniApp as TelegramMiniAppPage;
use App\Models\Business;
use App\Models\BusinessType;
use App\Models\Order;
use App\Models\Plan;
use App\Models\TelegramAccount;
use App\Models\TelegramMiniApp;
use App\Services\EntitlementService;
use App\Services\Telegram\TelegramInitDataValidator;
use App\Services\Telegram\TelegramMiniAppService;
use Illuminate\Http\Client\Request as HttpClientRequest;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\URL;
use Illuminate\Validation\ValidationException;
use Livewire\Livewire;
use Tests\TestCase;

class TelegramMiniAppTest extends TestCase
{
    private const MAIN_TOKEN = '123456789:AAFakeMainBotTokenForTestingPurposes12345';

    private const MAIN_SECRET = 'test_main_webhook_secret_token_987654';

    private const DISPLAY_TOKEN = '555111222:AAFakeDisplayBotTokenForTesting1234567';

    private const DISPLAY_SECRET = 'test_display_webhook_secret_token_654321';

    private const CUSTOM_TOKEN = '987654321:AAFakeCustomShopBotTokenForTesting123456';

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'app.url' => 'https://kbi.example.test',
            'services.telegram.bot_token' => self::MAIN_TOKEN,
            'services.telegram.bot_username' => 'KbiMainBot',
            'services.telegram.mini_app_short_name' => 'shop',
            'services.telegram.webhook_secret' => self::MAIN_SECRET,
            'services.telegram_display.bot_token' => self::DISPLAY_TOKEN,
            'services.telegram_display.bot_username' => 'KbiShopDisplayBot',
            'services.telegram_display.mini_app_short_name' => '',
            'services.telegram_display.direct_link' => true,
            'services.telegram_display.webhook_secret' => self::DISPLAY_SECRET,
        ]);
        URL::forceRootUrl('https://kbi.example.test');
        URL::forceScheme('https');
    }

    /** Build a cryptographically valid Telegram WebApp initData string. */
    private function makeInitData(array $user, ?string $token = null, ?int $authDate = null, array $extra = []): string
    {
        $params = array_merge($extra, [
            'auth_date' => (string) ($authDate ?? time()),
            'user' => json_encode($user, JSON_THROW_ON_ERROR),
        ]);
        ksort($params);

        $lines = [];
        foreach ($params as $k => $v) {
            $lines[] = $k.'='.$v;
        }
        $secretKey = hash_hmac('sha256', $token ?? self::MAIN_TOKEN, 'WebAppData', true);
        $params['hash'] = hash_hmac('sha256', implode("\n", $lines), $secretKey);

        return http_build_query($params, '', '&', PHP_QUERY_RFC3986);
    }

    public function test_init_data_validator_verifies_valid_signatures_and_rejects_tampered_or_expired_data(): void
    {
        $validator = app(TelegramInitDataValidator::class);
        $user = ['id' => 55501, 'first_name' => 'Sokha', 'username' => 'sokha_shop', 'language_code' => 'km'];

        $valid = $this->makeInitData($user);
        $parsed = $validator->validate($valid);
        $this->assertNotNull($parsed);
        $this->assertSame(55501, $parsed['user']['id']);
        $this->assertSame('sokha_shop', $parsed['user']['username']);

        // Tampered payload
        $tampered = str_replace('Sokha', 'Hacker', $valid);
        $this->assertNull($validator->validate($tampered));

        // Expired auth_date
        $expired = $this->makeInitData($user, authDate: time() - 100000);
        $this->assertNull($validator->validate($expired));

        // Wrong bot token
        $wrongToken = $this->makeInitData($user, token: self::CUSTOM_TOKEN);
        $this->assertNull($validator->validate($wrongToken));
    }

    public function test_main_webhook_enforces_secret_header_and_handles_unlinked_start(): void
    {
        Http::fake(['https://api.telegram.org/*' => Http::response(['ok' => true, 'result' => ['message_id' => 1]])]);

        $update = [
            'update_id' => 101,
            'message' => [
                'message_id' => 10,
                'from' => ['id' => 7001, 'first_name' => 'Dara', 'language_code' => 'en'],
                'chat' => ['id' => 7001, 'type' => 'private'],
                'text' => '/start',
            ],
        ];

        // Missing & wrong secret rejected
        $this->postJson(route('telegram.webhook.main'), $update)->assertForbidden();
        $this->postJson(route('telegram.webhook.main'), $update, ['X-Telegram-Bot-Api-Secret-Token' => 'wrong'])->assertForbidden();

        // Valid secret sends minimalist KBI Official welcome with Create Mini App, Sign In, and How it works buttons
        $this->postJson(route('telegram.webhook.main'), $update, ['X-Telegram-Bot-Api-Secret-Token' => self::MAIN_SECRET])
            ->assertOk()
            ->assertJson(['ok' => true]);

        Http::assertSent(function (HttpClientRequest $req): bool {
            if (! str_ends_with($req->url(), '/sendMessage')) {
                return false;
            }
            $keyboard = $req->data()['reply_markup']['inline_keyboard'] ?? [];

            return ($req->data()['chat_id'] ?? null) === 7001
                && str_contains((string) ($req->data()['text'] ?? ''), 'KBI Official')
                && ($keyboard[0][0]['web_app']['url'] ?? '') === route('telegram.connect', ['mode' => 'register'])
                && ($keyboard[1][0]['web_app']['url'] ?? '') === route('telegram.connect', ['mode' => 'login'])
                && ($keyboard[2][0]['callback_data'] ?? '') === 'flow:features';
        });

        // Tapping "How it works" sends clean minimalist overview with Create Mini App CTA
        $this->postJson(route('telegram.webhook.main'), [
            'update_id' => 1011,
            'callback_query' => [
                'id' => 'cb_feat_1',
                'from' => ['id' => 7001, 'first_name' => 'Dara', 'language_code' => 'en'],
                'message' => ['message_id' => 1, 'chat' => ['id' => 7001, 'type' => 'private']],
                'data' => 'flow:features',
            ],
        ], ['X-Telegram-Bot-Api-Secret-Token' => self::MAIN_SECRET])->assertOk();

        Http::assertSent(fn (HttpClientRequest $req) => str_ends_with($req->url(), '/editMessageText')
            && str_contains((string) ($req->data()['text'] ?? ''), 'How it works')
            && (($req->data()['reply_markup']['inline_keyboard'][0][0]['web_app']['url'] ?? '') === route('telegram.connect', ['mode' => 'register'])));
    }

    public function test_one_tap_portal_link_token_connects_owner_and_publishes_mini_app_from_bot(): void
    {
        Http::fake(['https://api.telegram.org/*' => Http::response(['ok' => true, 'result' => ['message_id' => 2]])]);

        // Free plan business should be allowed out of the box
        [$business, $owner] = $this->makeBusiness(plan: 'free');
        $this->clearTenant();

        $link = app(TelegramMiniAppService::class)->createLinkToken($owner, $business);
        $this->assertStringContainsString('https://t.me/KbiMainBot?start=link_', (string) $link['deep_link']);

        // Simulate owner tapping Start with the deep link token
        $this->postJson(route('telegram.webhook.main'), [
            'update_id' => 102,
            'message' => [
                'message_id' => 11,
                'from' => ['id' => 8001, 'first_name' => 'Vanna', 'username' => 'vanna_kbi', 'language_code' => 'en'],
                'chat' => ['id' => 8001, 'type' => 'private'],
                'text' => '/start link_'.$link['token'],
            ],
        ], ['X-Telegram-Bot-Api-Secret-Token' => self::MAIN_SECRET])->assertOk();

        $account = TelegramAccount::query()->where('user_id', $owner->id)->first();
        $this->assertNotNull($account);
        $this->assertSame(8001, $account->telegram_user_id);
        $this->assertSame($business->id, $account->active_business_id);

        // Reusing the same link token must fail
        $this->assertNull(app(TelegramMiniAppService::class)->consumeLinkToken($link['token'], ['id' => 9999], 9999));

        // Owner taps "Create & Publish Mini App" button inside KBI Main Bot
        $this->postJson(route('telegram.webhook.main'), [
            'update_id' => 103,
            'callback_query' => [
                'id' => 'cb_publish_1',
                'from' => ['id' => 8001, 'first_name' => 'Vanna', 'language_code' => 'en'],
                'message' => ['message_id' => 2, 'chat' => ['id' => 8001, 'type' => 'private']],
                'data' => 'app:publish',
            ],
        ], ['X-Telegram-Bot-Api-Secret-Token' => self::MAIN_SECRET])->assertOk();

        $miniApp = TelegramMiniApp::withoutGlobalScopes()->where('business_id', $business->id)->firstOrFail();
        $this->assertTrue($miniApp->is_enabled);
        $this->assertSame('shared', $miniApp->mode);

        // Customer opens /start shop_<slug> via KBI Main Bot and gets WebApp button
        $this->postJson(route('telegram.webhook.main'), [
            'update_id' => 104,
            'message' => [
                'message_id' => 12,
                'from' => ['id' => 9001, 'first_name' => 'Buyer', 'language_code' => 'en'],
                'chat' => ['id' => 9001, 'type' => 'private'],
                'text' => '/start shop_'.$business->slug,
            ],
        ], ['X-Telegram-Bot-Api-Secret-Token' => self::MAIN_SECRET])->assertOk();

        Http::assertSent(fn (HttpClientRequest $req) => str_ends_with($req->url(), '/sendMessage')
            && ($req->data()['chat_id'] ?? null) === 9001
            && (($req->data()['reply_markup']['inline_keyboard'][0][0]['web_app']['url'] ?? '') === route('telegram.shop', $business->slug)));
    }

    public function test_owner_can_connect_own_botfather_bot_and_shop_webhook_responds(): void
    {
        Http::fake([
            'https://api.telegram.org/bot'.self::CUSTOM_TOKEN.'/getMe' => Http::response([
                'ok' => true,
                'result' => ['id' => 999888, 'is_bot' => true, 'first_name' => 'Angkor Cafe Bot', 'username' => 'AngkorCafeBot'],
            ]),
            'https://api.telegram.org/*' => Http::response(['ok' => true, 'result' => true]),
        ]);

        [$business, $owner] = $this->makeBusiness();
        $this->clearTenant();
        app(TelegramMiniAppService::class)->linkTelegramUser($owner, ['id' => 8100, 'first_name' => 'Owner', 'language_code' => 'en'], 8100, $business);

        // Step 1: tap bot:setup
        $this->postJson(route('telegram.webhook.main'), [
            'update_id' => 201,
            'callback_query' => [
                'id' => 'cb_bot_1',
                'from' => ['id' => 8100, 'first_name' => 'Owner', 'language_code' => 'en'],
                'message' => ['message_id' => 5, 'chat' => ['id' => 8100, 'type' => 'private']],
                'data' => 'bot:setup',
            ],
        ], ['X-Telegram-Bot-Api-Secret-Token' => self::MAIN_SECRET])->assertOk();

        // Step 2: paste @BotFather token
        $this->postJson(route('telegram.webhook.main'), [
            'update_id' => 202,
            'message' => [
                'message_id' => 6,
                'from' => ['id' => 8100, 'first_name' => 'Owner', 'language_code' => 'en'],
                'chat' => ['id' => 8100, 'type' => 'private'],
                'text' => self::CUSTOM_TOKEN,
            ],
        ], ['X-Telegram-Bot-Api-Secret-Token' => self::MAIN_SECRET])->assertOk();

        $miniApp = TelegramMiniApp::withoutGlobalScopes()->where('business_id', $business->id)->firstOrFail();
        $this->assertTrue($miniApp->hasCustomBot());
        $this->assertSame('AngkorCafeBot', $miniApp->custom_bot_username);
        $this->assertNotNull($miniApp->webhook_secret);
        $this->assertNotNull($miniApp->webhook_registered_at);

        // Token message must have been deleted for security hygiene
        Http::assertSent(fn (HttpClientRequest $req) => str_ends_with($req->url(), '/deleteMessage') && ($req->data()['message_id'] ?? null) === 6);
        // Custom bot webhook and menu button must have been registered
        Http::assertSent(fn (HttpClientRequest $req) => str_contains($req->url(), self::CUSTOM_TOKEN.'/setWebhook')
            && ($req->data()['url'] ?? '') === route('telegram.webhook.shop', $business->slug));
        Http::assertSent(fn (HttpClientRequest $req) => str_contains($req->url(), self::CUSTOM_TOKEN.'/setChatMenuButton')
            && ($req->data()['menu_button']['web_app']['url'] ?? '') === route('telegram.shop', $business->slug));

        // Another business cannot hijack the same bot token
        [$otherBiz, $otherOwner] = $this->makeBusiness();
        $this->clearTenant();
        $this->expectException(ValidationException::class);
        try {
            app(TelegramMiniAppService::class)->connectCustomBot($otherBiz, $otherOwner, self::CUSTOM_TOKEN);
        } finally {
            // Test custom bot webhook rejects bad secret and accepts valid secret
            $shopUpdate = [
                'update_id' => 301,
                'message' => [
                    'message_id' => 20,
                    'from' => ['id' => 9500, 'first_name' => 'Customer'],
                    'chat' => ['id' => 9500, 'type' => 'private'],
                    'text' => '/start',
                ],
            ];
            $this->postJson(route('telegram.webhook.shop', $business->slug), $shopUpdate, ['X-Telegram-Bot-Api-Secret-Token' => 'bad'])->assertForbidden();
            $this->postJson(route('telegram.webhook.shop', $business->slug), $shopUpdate, ['X-Telegram-Bot-Api-Secret-Token' => $miniApp->webhook_secret])->assertOk();

            Http::assertSent(fn (HttpClientRequest $req) => str_contains($req->url(), self::CUSTOM_TOKEN.'/sendMessage')
                && ($req->data()['chat_id'] ?? null) === 9500
                && (($req->data()['reply_markup']['inline_keyboard'][0][0]['web_app']['url'] ?? '') === route('telegram.shop', $business->slug)));
        }
    }

    public function test_owner_can_register_and_manage_mini_app_via_connect_mini_app_api_with_tenant_isolation(): void
    {
        Http::fake(['https://api.telegram.org/*' => Http::response(['ok' => true, 'result' => ['message_id' => 1]])]);

        // Telegram Mini App routes allow framing by Telegram Web while login keeps SAMEORIGIN
        $this->get(route('telegram.connect'))
            ->assertOk()
            ->assertHeaderMissing('X-Frame-Options')
            ->assertHeader('Content-Security-Policy', "frame-ancestors 'self' https://web.telegram.org https://*.telegram.org");

        $this->get(route('login'))
            ->assertOk()
            ->assertHeader('X-Frame-Options', 'SAMEORIGIN');

        // Missing initData is rejected with 401
        $this->postJson(route('telegram.api.connect.status'))->assertUnauthorized();

        $tgUser = ['id' => 44001, 'first_name' => 'Bopha', 'username' => 'bopha_owner', 'language_code' => 'en'];
        $initData = $this->makeInitData($tgUser);

        $this->postJson(route('telegram.api.connect.status'), [], ['X-Telegram-Init-Data' => $initData])
            ->assertOk()
            ->assertJson(['linked' => false]);

        $typeId = BusinessType::query()->where('key', 'electronics')->value('id');
        $regRes = $this->postJson(route('telegram.api.connect.register'), [
            'name' => 'Bopha Chan',
            'email' => 'bopha@shop.test',
            'phone' => '012345678',
            'password' => 'StrongPass123',
            'business_name' => 'Bopha Gadgets',
            'business_type_id' => $typeId,
            'base_currency' => 'USD',
        ], ['X-Telegram-Init-Data' => $initData])
            ->assertCreated()
            ->assertJson(['linked' => true]);

        $slug = $regRes->json('businesses.0.slug');
        $this->assertNotEmpty($slug);
        $this->assertTrue($regRes->json('businesses.0.mini_app.is_enabled'));
        // Non-menu business type automatically defaults to showing all active products
        $this->assertTrue($regRes->json('businesses.0.mini_app.show_all_products'));

        // Owner updates their own business Mini App settings
        $this->postJson(route('telegram.api.connect.businesses.settings', $slug), [
            'is_enabled' => true,
            'show_all_products' => true,
            'pickup_enabled' => true,
            'delivery_enabled' => true,
            'takeaway_enabled' => false,
            'button_text_en' => 'Shop Gadgets',
            'button_text_km' => 'ទិញឧបករណ៍',
            'welcome_message_en' => 'Welcome to Bopha Gadgets!',
        ], ['X-Telegram-Init-Data' => $initData])
            ->assertOk()
            ->assertJsonPath('businesses.0.mini_app.delivery_enabled', true)
            ->assertJsonPath('businesses.0.mini_app.button_text_en', 'Shop Gadgets');

        // Cross-tenant isolation: cannot modify another business
        [$otherBiz] = $this->makeBusiness();
        $this->clearTenant();
        $this->postJson(route('telegram.api.connect.businesses.settings', $otherBiz->slug), [
            'is_enabled' => true,
            'show_all_products' => true,
            'pickup_enabled' => true,
            'delivery_enabled' => false,
            'takeaway_enabled' => false,
        ], ['X-Telegram-Init-Data' => $initData])->assertForbidden();
    }

    public function test_customer_can_browse_mini_app_storefront_place_order_and_track_status(): void
    {
        // Electronics shop on Free plan with a product that has show_on_menu = false
        [$business, $owner] = $this->makeBusiness(type: 'electronics', plan: 'free');
        $business->forceFill(['menu_published' => false, 'online_ordering_enabled' => false])->save();
        $variant = $this->product($business, $owner, price: '12.50', stock: 10, extra: [
            'name_en' => 'USB-C Charger',
            'name_km' => 'ឆ្នាំងសាក USB-C',
            'show_on_menu' => false,
        ]);
        $this->clearTenant();

        // Unpublished Mini App returns 404 to customers, but 200 preview to owner
        $this->get(route('telegram.shop', $business->slug))->assertNotFound();
        $this->actingAs($owner)->get(route('telegram.shop', $business->slug))->assertOk()->assertSee('Preview');

        // Publish Telegram Mini App
        $miniApp = app(TelegramMiniAppService::class)->updateSettings($business, $owner, [
            'is_enabled' => true,
            'show_all_products' => true,
            'pickup_enabled' => true,
            'delivery_enabled' => true,
            'takeaway_enabled' => false,
        ]);
        $this->assertTrue($miniApp->is_enabled);

        // Direct launch route renders the shop immediately (zero redirect, 1-tap launch)
        $this->get(route('telegram.launch', ['tgWebAppStartParam' => 'shop_'.$business->slug]))
            ->assertOk()
            ->assertSee('USB-C Charger');

        // Direct launch route with no startapp shows the customer shop directory (not owner builder)
        $this->get(route('telegram.launch'))
            ->assertOk()
            ->assertSee($business->name)
            ->assertDontSee('KBI Owner Studio');

        // Guest sees the published product
        auth()->logout();
        $this->get(route('telegram.shop', $business->slug))
            ->assertOk()
            ->assertSee('USB-C Charger')
            ->assertHeaderMissing('X-Frame-Options');

        // Delivery order without address fails validation
        $this->postJson(route('telegram.shop.order', $business->slug), [
            'items' => [['variant_id' => $variant->id, 'quantity' => 1]],
            'details' => ['fulfillment' => 'delivery', 'name' => 'Nita', 'phone' => '012999888', 'address' => ''],
            'idempotency_key' => 'tgorderkey000001',
        ])->assertStatus(422);

        // Valid order is re-priced server-side (tampered price ignored) & channel = telegram
        $res = $this->postJson(route('telegram.shop.order', $business->slug), [
            'items' => [['variant_id' => $variant->id, 'quantity' => 2, 'unit' => 1, 'price' => 1]],
            'details' => [
                'fulfillment' => 'delivery',
                'name' => 'Nita',
                'phone' => '012999888',
                'address' => 'Street 271, Phnom Penh',
                'note' => 'Call on arrival',
            ],
            'idempotency_key' => 'tgorderkey000002',
        ])->assertCreated()->assertJson(['ok' => true]);

        $order = Order::withoutGlobalScopes()->where('business_id', $business->id)->firstOrFail();
        $this->assertSame('telegram', $order->channel);
        $this->assertSame('delivery', $order->fulfillment);
        $this->assertSame(2500, $order->total_minor);
        $this->assertSame('Street 271, Phnom Penh', $order->delivery_address);
        $this->assertNotNull($order->customer_id);

        // Idempotent retry returns the same order without creating a second one
        $this->postJson(route('telegram.shop.order', $business->slug), [
            'items' => [['variant_id' => $variant->id, 'quantity' => 2]],
            'details' => [
                'fulfillment' => 'delivery',
                'name' => 'Nita',
                'phone' => '012999888',
                'address' => 'Street 271, Phnom Penh',
            ],
            'idempotency_key' => 'tgorderkey000002',
        ])->assertCreated()->assertJsonPath('order.tracking_token', $order->tracking_token);
        $this->assertSame(1, Order::withoutGlobalScopes()->where('business_id', $business->id)->count());

        // Live order status endpoint works
        $this->getJson(route('telegram.order.status', $order->tracking_token))
            ->assertOk()
            ->assertJsonPath('order.display_number', $order->displayNumber())
            ->assertJsonPath('order.status', 'new');
    }

    public function test_portal_page_enforces_permissions_and_plan_entitlement(): void
    {
        [$business, $owner] = $this->makeBusiness(plan: 'free');
        $cashier = $this->addMember($business, 'cashier');

        // Cashier cannot access /app/telegram
        $this->actingAs($cashier)->get(route('app.telegram'))->assertForbidden();

        // Owner can access, generate 1-tap connect link, and save settings
        $this->actingAs($owner)->get(route('app.telegram'))->assertOk()->assertSee('Telegram Mini App');

        $this->actAs($owner, $business);
        Livewire::test(TelegramMiniAppPage::class)
            ->call('generateConnectLink')
            ->assertSet('connectLink', fn ($v) => is_string($v) && str_contains($v, 'https://t.me/KbiMainBot?start=link_'))
            ->set('form.is_enabled', true)
            ->set('form.pickup_enabled', true)
            ->set('form.delivery_enabled', true)
            ->call('saveSettings')
            ->assertHasNoErrors();

        $this->assertTrue(TelegramMiniApp::withoutGlobalScopes()->where('business_id', $business->id)->value('is_enabled'));

        // If an admin later disables telegram_mini_app on Free plan, publishing is blocked
        $freePlan = Plan::query()->where('slug', 'free')->firstOrFail();
        $freePlan->entitlements()->updateOrCreate(['key' => 'telegram_mini_app'], ['value' => '0']);
        app(EntitlementService::class)->flush();

        Livewire::test(TelegramMiniAppPage::class)
            ->set('form.is_enabled', true)
            ->call('saveSettings')
            ->assertHasErrors('form.is_enabled');
    }

    public function test_owner_can_sign_in_with_existing_kbi_account_create_business_and_disconnect_via_mini_app(): void
    {
        Http::fake(['https://api.telegram.org/*' => Http::response(['ok' => true, 'result' => ['message_id' => 1]])]);

        [$business, $owner] = $this->makeBusiness();
        $owner->forceFill(['password' => 'MySecretPass123'])->save();
        $this->clearTenant();

        $initData = $this->makeInitData(['id' => 77001, 'first_name' => 'Kosal', 'language_code' => 'km']);

        // Wrong password rejected
        $this->postJson(route('telegram.api.connect.login'), [
            'email' => $owner->email,
            'password' => 'WrongPassword123',
        ], ['X-Telegram-Init-Data' => $initData])->assertStatus(422);

        // Valid login links KBI account
        $this->postJson(route('telegram.api.connect.login'), [
            'email' => $owner->email,
            'password' => 'MySecretPass123',
        ], ['X-Telegram-Init-Data' => $initData])
            ->assertOk()
            ->assertJsonPath('linked', true)
            ->assertJsonPath('user.email', $owner->email)
            ->assertJsonPath('businesses.0.slug', $business->slug);

        // Owner can create an additional business right inside Telegram
        $typeId = BusinessType::query()->where('key', 'retail')->value('id');
        $this->postJson(route('telegram.api.connect.businesses.create'), [
            'name' => 'Second Shop',
            'business_type_id' => $typeId,
            'base_currency' => 'KHR',
        ], ['X-Telegram-Init-Data' => $initData])
            ->assertCreated()
            ->assertJsonCount(2, 'businesses');

        // Disconnect removes telegram link
        $this->deleteJson(route('telegram.api.connect.account.disconnect'), [], ['X-Telegram-Init-Data' => $initData])
            ->assertOk()
            ->assertJson(['linked' => false]);

        $this->assertDatabaseMissing('telegram_accounts', ['telegram_user_id' => 77001]);
    }

    public function test_telegram_setup_artisan_command_registers_webhook_commands_and_menu_button(): void
    {
        Http::fake([
            'https://api.telegram.org/bot'.self::MAIN_TOKEN.'/getMe' => Http::response([
                'ok' => true,
                'result' => ['id' => 123456, 'is_bot' => true, 'first_name' => 'KBI Bot', 'username' => 'KbiMainBot'],
            ]),
            'https://api.telegram.org/bot'.self::DISPLAY_TOKEN.'/getMe' => Http::response([
                'ok' => true,
                'result' => ['id' => 654321, 'is_bot' => true, 'first_name' => 'KBI Shops', 'username' => 'KbiShopDisplayBot'],
            ]),
            'https://api.telegram.org/*' => Http::response(['ok' => true, 'result' => true]),
        ]);

        $this->artisan('kbi:telegram-setup')
            ->expectsOutputToContain('Connected to KBI Main Bot: @KbiMainBot')
            ->expectsOutputToContain('Connected to Display Bot: @KbiShopDisplayBot')
            ->expectsOutputToContain('Webhook registered:')
            ->expectsOutputToContain('Display bot webhook registered:')
            ->assertExitCode(0);

        Http::assertSent(fn (HttpClientRequest $req) => str_contains($req->url(), self::MAIN_TOKEN.'/setWebhook')
            && ($req->data()['url'] ?? '') === route('telegram.webhook.main')
            && ($req->data()['secret_token'] ?? '') === self::MAIN_SECRET);
        Http::assertSent(fn (HttpClientRequest $req) => str_contains($req->url(), self::DISPLAY_TOKEN.'/setWebhook')
            && ($req->data()['url'] ?? '') === route('telegram.webhook.display')
            && ($req->data()['secret_token'] ?? '') === self::DISPLAY_SECRET);
    }

    public function test_display_bot_hosts_customer_shops_and_order_receipts_go_to_owner_in_kbi_official_bot(): void
    {
        Http::fake(['https://api.telegram.org/*' => Http::response(['ok' => true, 'result' => ['message_id' => 55]])]);

        [$business, $owner] = $this->makeBusiness(type: 'electronics', plan: 'free');
        $variant = $this->product($business, $owner, price: '19.00', stock: 10, extra: [
            'name_en' => 'Wireless Mouse',
            'show_on_menu' => true,
        ]);
        $this->clearTenant();

        $miniApp = app(TelegramMiniAppService::class)->updateSettings($business, $owner, [
            'is_enabled' => true,
            'show_all_products' => true,
            'pickup_enabled' => true,
            'delivery_enabled' => true,
            'takeaway_enabled' => false,
        ]);
        // Shared shop link uses the 1-tap Direct Link format (?startapp=shop_<slug>) on the Display Bot
        $this->assertSame('https://t.me/KbiShopDisplayBot?startapp=shop_'.$business->slug, $miniApp->primaryShareUrl($business));

        // Link owner to KBI Official bot
        app(TelegramMiniAppService::class)->linkTelegramUser($owner, ['id' => 88101, 'first_name' => 'Owner', 'language_code' => 'en'], 88101, $business);

        // Display Bot rejects bad secret and lists live shops on plain /start
        $this->postJson(route('telegram.webhook.display'), [
            'update_id' => 501,
            'message' => [
                'message_id' => 1,
                'from' => ['id' => 99101, 'first_name' => 'Shopper', 'language_code' => 'en'],
                'chat' => ['id' => 99101, 'type' => 'private'],
                'text' => '/start',
            ],
        ], ['X-Telegram-Bot-Api-Secret-Token' => 'wrong'])->assertForbidden();

        $this->postJson(route('telegram.webhook.display'), [
            'update_id' => 502,
            'message' => [
                'message_id' => 2,
                'from' => ['id' => 99101, 'first_name' => 'Shopper', 'language_code' => 'en'],
                'chat' => ['id' => 99101, 'type' => 'private'],
                'text' => '/start',
            ],
        ], ['X-Telegram-Bot-Api-Secret-Token' => self::DISPLAY_SECRET])->assertOk();

        Http::assertSent(fn (HttpClientRequest $req) => str_contains($req->url(), self::DISPLAY_TOKEN.'/sendMessage')
            && ($req->data()['chat_id'] ?? null) === 99101
            && (($req->data()['reply_markup']['inline_keyboard'][0][0]['web_app']['url'] ?? '') === route('telegram.shop', $business->slug)));

        // Customer places a delivery order -> KBI Official Bot sends clean Order Receipt with Confirm/Decline to owner
        $orderRes = $this->postJson(route('telegram.shop.order', $business->slug), [
            'items' => [['variant_id' => $variant->id, 'quantity' => 1]],
            'details' => [
                'fulfillment' => 'delivery',
                'name' => 'Shopper',
                'phone' => '012444555',
                'address' => 'St. 2004, Phnom Penh',
            ],
            'idempotency_key' => 'receiptflowkey001',
        ])->assertCreated();

        $order = Order::withoutGlobalScopes()->where('business_id', $business->id)->firstOrFail();
        $this->assertSame('Waiting for shop to confirm', $orderRes->json('order.customer_headline'));

        Http::assertSent(fn (HttpClientRequest $req) => str_contains($req->url(), self::MAIN_TOKEN.'/sendMessage')
            && ($req->data()['chat_id'] ?? null) === 88101
            && str_contains((string) ($req->data()['text'] ?? ''), 'Wireless Mouse')
            && (($req->data()['reply_markup']['inline_keyboard'][0][0]['callback_data'] ?? '') === 'ord:accept:'.$order->id));

        // Owner taps "Confirm Order" in KBI Official Bot -> edits receipt to show "Out for Delivery" button
        $this->postJson(route('telegram.webhook.main'), [
            'update_id' => 503,
            'callback_query' => [
                'id' => 'cb_ord_1',
                'from' => ['id' => 88101, 'first_name' => 'Owner', 'language_code' => 'en'],
                'message' => ['message_id' => 55, 'chat' => ['id' => 88101, 'type' => 'private']],
                'data' => 'ord:accept:'.$order->id,
            ],
        ], ['X-Telegram-Bot-Api-Secret-Token' => self::MAIN_SECRET])->assertOk();

        $this->assertSame('accepted', $order->fresh()->status->value);
        Http::assertSent(fn (HttpClientRequest $req) => str_contains($req->url(), self::MAIN_TOKEN.'/editMessageText')
            && (($req->data()['reply_markup']['inline_keyboard'][0][0]['callback_data'] ?? '') === 'ord:ready:'.$order->id));

        // Owner taps "Out for Delivery" -> customer tracker shows "Waiting for delivery"
        $this->postJson(route('telegram.webhook.main'), [
            'update_id' => 504,
            'callback_query' => [
                'id' => 'cb_ord_2',
                'from' => ['id' => 88101, 'first_name' => 'Owner', 'language_code' => 'en'],
                'message' => ['message_id' => 55, 'chat' => ['id' => 88101, 'type' => 'private']],
                'data' => 'ord:ready:'.$order->id,
            ],
        ], ['X-Telegram-Bot-Api-Secret-Token' => self::MAIN_SECRET])->assertOk();

        $this->getJson(route('telegram.order.status', $order->tracking_token))
            ->assertOk()
            ->assertJsonPath('order.customer_headline', 'Waiting for delivery');

        // Owner taps "Mark Delivered" -> completed
        $this->postJson(route('telegram.webhook.main'), [
            'update_id' => 505,
            'callback_query' => [
                'id' => 'cb_ord_3',
                'from' => ['id' => 88101, 'first_name' => 'Owner', 'language_code' => 'en'],
                'message' => ['message_id' => 55, 'chat' => ['id' => 88101, 'type' => 'private']],
                'data' => 'ord:complete:'.$order->id,
            ],
        ], ['X-Telegram-Bot-Api-Secret-Token' => self::MAIN_SECRET])->assertOk();

        $this->assertSame('completed', $order->fresh()->status->value);
    }

    public function test_owner_can_list_add_and_edit_products_inside_telegram_mini_app(): void
    {
        [$business, $owner] = $this->makeBusiness();
        $this->clearTenant();

        app(TelegramMiniAppService::class)->linkTelegramUser($owner, ['id' => 77201, 'first_name' => 'Owner', 'language_code' => 'en'], 77201, $business);
        $initData = $this->makeInitData(['id' => 77201, 'first_name' => 'Owner', 'language_code' => 'en']);

        // Add product
        $created = $this->postJson(route('telegram.api.connect.businesses.products.create', $business->slug), [
            'name_en' => 'Matcha Latte',
            'name_km' => 'ម៉ាតឆាឡាតេ',
            'price' => '2.75',
            'show_on_menu' => true,
        ], ['X-Telegram-Init-Data' => $initData])
            ->assertCreated()
            ->assertJsonPath('products.0.name_en', 'Matcha Latte')
            ->assertJsonPath('products.0.price_minor', 275);

        $productId = $created->json('products.0.id');

        // Update price & toggle availability
        $this->patchJson(route('telegram.api.connect.businesses.products.update', [$business->slug, $productId]), [
            'price' => '3.25',
            'is_available' => false,
        ], ['X-Telegram-Init-Data' => $initData])
            ->assertOk()
            ->assertJsonPath('products.0.price_minor', 325)
            ->assertJsonPath('products.0.is_available', false);
    }

    public function test_ephemeral_quick_tunnel_uses_live_webhook_link_and_refreshes_existing_chat_buttons_on_restart(): void
    {
        Http::fake([
            'https://api.telegram.org/bot'.self::MAIN_TOKEN.'/getMe' => Http::response([
                'ok' => true, 'result' => ['id' => 123456, 'is_bot' => true, 'first_name' => 'KBI', 'username' => 'KbiMainBot'],
            ]),
            'https://api.telegram.org/bot'.self::DISPLAY_TOKEN.'/getMe' => Http::response([
                'ok' => true, 'result' => ['id' => 654321, 'is_bot' => true, 'first_name' => 'KBI Shops', 'username' => 'KbiShopDisplayBot'],
            ]),
            'https://api.telegram.org/*' => Http::response(['ok' => true, 'result' => ['message_id' => 77]]),
        ]);

        [$business, $owner] = $this->makeBusiness();
        $this->clearTenant();
        $miniApp = app(TelegramMiniAppService::class)->setPublished($business, $owner, true);
        app(TelegramMiniAppService::class)->linkTelegramUser($owner, ['id' => 66100, 'first_name' => 'Owner', 'language_code' => 'en'], 66100, $business);

        // Direct Telegram Mini App link ALWAYS opens inside the Display Bot (?startapp=shop_<slug>),
        // never redirecting to an external website or requiring a /start button tap.
        config(['app.url' => 'https://old-random-tunnel.trycloudflare.com']);
        URL::forceRootUrl('https://old-random-tunnel.trycloudflare.com');
        $this->assertTrue(TelegramMiniApp::isEphemeralHost());
        $this->assertSame('https://t.me/KbiShopDisplayBot?startapp=shop_'.$business->slug, $miniApp->directMiniAppUrl($business));
        $this->assertSame('https://t.me/KbiShopDisplayBot?startapp=shop_'.$business->slug, $miniApp->primaryShareUrl($business));

        // Customer opens Display Bot & Owner opens KBI Official Bot -> both messages are tracked
        $this->postJson(route('telegram.webhook.display'), [
            'update_id' => 801,
            'message' => [
                'message_id' => 1,
                'from' => ['id' => 66200, 'first_name' => 'Buyer', 'language_code' => 'en'],
                'chat' => ['id' => 66200, 'type' => 'private'],
                'text' => '/start shop_'.$business->slug,
            ],
        ], ['X-Telegram-Bot-Api-Secret-Token' => self::DISPLAY_SECRET])->assertOk();

        $this->postJson(route('telegram.webhook.main'), [
            'update_id' => 802,
            'message' => [
                'message_id' => 2,
                'from' => ['id' => 66100, 'first_name' => 'Owner', 'language_code' => 'en'],
                'chat' => ['id' => 66100, 'type' => 'private'],
                'text' => '/start',
            ],
        ], ['X-Telegram-Bot-Api-Secret-Token' => self::MAIN_SECRET])->assertOk();

        $this->assertDatabaseHas('telegram_display_sessions', ['chat_id' => 66200, 'message_id' => 77, 'slug' => $business->slug]);
        $this->assertDatabaseHas('telegram_accounts', ['telegram_user_id' => 66100, 'last_menu_message_id' => 77]);

        // Simulate restarting ./host.sh with a BRAND NEW Cloudflare tunnel URL
        config(['app.url' => 'https://brand-new-tunnel.trycloudflare.com']);
        URL::forceRootUrl('https://brand-new-tunnel.trycloudflare.com');

        $this->artisan('kbi:telegram-setup')
            ->expectsOutputToContain('Refreshed existing chat buttons in place (owners: 1, shoppers: 1).')
            ->assertExitCode(0);

        // Both previously sent messages must be edited in place with the BRAND NEW tunnel URL!
        Http::assertSent(fn (HttpClientRequest $req) => str_contains($req->url(), self::DISPLAY_TOKEN.'/editMessageText')
            && ($req->data()['chat_id'] ?? null) === 66200
            && ($req->data()['message_id'] ?? null) === 77
            && (($req->data()['reply_markup']['inline_keyboard'][0][0]['web_app']['url'] ?? '') === 'https://brand-new-tunnel.trycloudflare.com/tg/shop/'.$business->slug));

        Http::assertSent(fn (HttpClientRequest $req) => str_contains($req->url(), self::MAIN_TOKEN.'/editMessageText')
            && ($req->data()['chat_id'] ?? null) === 66100
            && ($req->data()['message_id'] ?? null) === 77
            && str_contains((string) ($req->data()['text'] ?? ''), 'https://t.me/KbiShopDisplayBot?startapp=shop_'.$business->slug)
            && (($req->data()['reply_markup']['inline_keyboard'][0][0]['web_app']['url'] ?? '') === 'https://brand-new-tunnel.trycloudflare.com/tg/connect'));

        // On a permanent custom domain, 1-tap ?startapp= stays identical
        config(['app.url' => 'https://kbi.example.com']);
        URL::forceRootUrl('https://kbi.example.com');
        $this->assertFalse(TelegramMiniApp::isEphemeralHost());
        $this->assertSame('https://t.me/KbiShopDisplayBot?startapp=shop_'.$business->slug, $miniApp->primaryShareUrl($business));
    }

    public function test_restaurant_and_cafe_combines_digital_menu_and_products_in_mini_app(): void
    {
        Http::fake(['https://api.telegram.org/*' => Http::response(['ok' => true, 'result' => ['message_id' => 91]])]);

        [$business, $owner] = $this->makeBusiness(type: 'restaurant', plan: 'free');
        $menuVariant = $this->product($business, $owner, price: '2.50', extra: [
            'name_en' => 'Iced Latte',
            'show_on_menu' => true,
        ]);
        $retailVariant = $this->product($business, $owner, price: '9.00', extra: [
            'name_en' => 'House Coffee Beans 250g',
            'show_on_menu' => false,
        ]);
        $this->clearTenant();

        $miniApp = app(TelegramMiniAppService::class)->setPublished($business, $owner, true);
        // Even if show_all_products was explicitly toggled off on an older row, restaurant/cafe combines both
        $miniApp->forceFill(['show_all_products' => false])->save();

        $this->assertTrue(TelegramMiniApp::isFoodOrCafe($business));
        $this->assertTrue($miniApp->includesAllProducts($business));
        $this->assertSame(2, app(TelegramMiniAppService::class)->visibleProductCount($business, $miniApp));

        // Direct launch via ?tgWebAppStartParam=shop_<slug> renders BOTH digital menu + regular product immediately
        $this->get(route('telegram.launch', ['tgWebAppStartParam' => 'shop_'.$business->slug]))
            ->assertOk()
            ->assertSee('Iced Latte')
            ->assertSee('House Coffee Beans 250g')
            ->assertSee('Digital menu');

        // Customer can order BOTH a digital menu item and a retail product together in one Telegram order
        $this->postJson(route('telegram.shop.order', $business->slug), [
            'idempotency_key' => 'combined_cafe_order_001',
            'items' => [
                ['variant_id' => $menuVariant->id, 'quantity' => 1],
                ['variant_id' => $retailVariant->id, 'quantity' => 1],
            ],
            'details' => [
                'fulfillment' => 'pickup',
                'name' => 'Dara',
                'phone' => '012999888',
            ],
        ])->assertCreated()
            ->assertJsonPath('ok', true)
            ->assertJsonPath('order.total_minor', 1150);
    }

    public function test_mobile_orders_bridge_api_and_portal_alerts_sync_telegram_orders(): void
    {
        Http::fake(['https://api.telegram.org/*' => Http::response(['ok' => true, 'result' => ['message_id' => 92]])]);

        [$business, $owner] = $this->makeBusiness(type: 'restaurant', plan: 'free');
        $owner->forceFill(['password' => 'secret-pass-1234'])->save();
        $variant = $this->product($business, $owner, price: '3.50', extra: [
            'name_en' => 'Matcha Latte',
            'show_on_menu' => true,
        ]);
        $this->clearTenant();

        app(TelegramMiniAppService::class)->setPublished($business, $owner, true);

        // Customer places an order via Telegram Mini App
        $this->postJson(route('telegram.shop.order', $business->slug), [
            'idempotency_key' => 'mobile_alert_order_001',
            'items' => [['variant_id' => $variant->id, 'quantity' => 2]],
            'details' => [
                'fulfillment' => 'pickup',
                'name' => 'Sophea',
                'phone' => '012333444',
            ],
        ])->assertCreated();

        // Mobile app logs in and receives the Telegram order in Flutter-ready shape
        $login = $this->postJson(route('mobile.api.login'), [
            'email' => $owner->email,
            'password' => 'secret-pass-1234',
            'device_name' => 'Owner iPhone',
        ])->assertOk()->assertJsonPath('ok', true);

        $token = (string) $login->json('token');
        $this->assertNotEmpty($token);

        $ordersRes = $this->getJson(route('mobile.api.orders.index', ['business_id' => $business->id]), [
            'Authorization' => 'Bearer '.$token,
        ])->assertOk()
            ->assertJsonPath('ok', true)
            ->assertJsonPath('orders.0.source', 'telegram')
            ->assertJsonPath('orders.0.status', 'newOrder')
            ->assertJsonPath('orders.0.customerName', 'Sophea')
            ->assertJsonPath('orders.0.lines.0.basePriceCents', 350);

        $kbiOrderId = (int) $ordersRes->json('orders.0.kbi_order_id');

        // Portal alerts endpoint returns the live unaccepted Telegram order
        $this->actingAs($owner)
            ->getJson(route('app.orders.alerts'))
            ->assertOk()
            ->assertJsonPath('orders.0.id', $kbiOrderId)
            ->assertJsonPath('orders.0.channel', 'telegram');

        // Mobile app accepts the order in 1 tap -> updates KBI database & order status
        $this->postJson(route('mobile.api.orders.status', ['orderId' => $kbiOrderId]), [
            'status' => 'accepted',
        ], [
            'Authorization' => 'Bearer '.$token,
        ])->assertOk()
            ->assertJsonPath('ok', true)
            ->assertJsonPath('order.status', 'accepted');

        // Logout revokes mobile token
        $this->postJson(route('mobile.api.logout'), [], ['Authorization' => 'Bearer '.$token])->assertOk();
        $this->getJson(route('mobile.api.orders.index'), ['Authorization' => 'Bearer '.$token])->assertUnauthorized();
    }
}
