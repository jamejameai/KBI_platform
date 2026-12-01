<?php

namespace App\Http\Controllers\Telegram;

use App\Http\Controllers\Controller;
use App\Models\Business;
use App\Models\BusinessType;
use App\Models\Product;
use App\Models\ProductCategory;
use App\Models\TelegramAccount;
use App\Models\TelegramMiniApp;
use App\Models\User;
use App\Services\AuditLogger;
use App\Services\BusinessRegistrar;
use App\Services\EntitlementService;
use App\Services\ProductService;
use App\Services\Telegram\MainBotHandler;
use App\Services\Telegram\TelegramInitDataValidator;
use App\Services\Telegram\TelegramMiniAppService;
use App\Support\CurrentBusiness;
use App\Support\Money;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Str;
use Illuminate\Validation\Rules\Password;
use Illuminate\Validation\ValidationException;
use Illuminate\View\View;

class OwnerMiniAppController extends Controller
{
    public function show(Request $request): View
    {
        $lang = $request->query('lang');
        if (in_array($lang, ['en', 'km'], true)) {
            app()->setLocale($lang);
        }

        $mode = $request->query('mode');

        return view('telegram.connect', [
            'botUsername' => (string) config('services.telegram.bot_username'),
            'initialTab' => (string) $request->query('tab', ''),
            'initialMode' => in_array($mode, ['login', 'register'], true) ? $mode : 'register',
            'businessTypes' => BusinessType::query()->orderBy('sort')->get()->map(fn (BusinessType $t) => [
                'id' => $t->id,
                'key' => $t->key,
                'name_en' => $t->name_en,
                'name_km' => $t->name_km,
            ])->values()->all(),
        ]);
    }

    public function status(
        Request $request,
        TelegramInitDataValidator $validator,
        TelegramMiniAppService $service,
        EntitlementService $entitlements,
    ): JsonResponse {
        $tg = $this->verifyInitData($request, $validator);
        $account = TelegramAccount::query()
            ->with('user')
            ->where('telegram_user_id', $tg['user']['id'])
            ->first();

        if (! $account || ! $account->user || ! $account->user->isActive()) {
            return response()->json([
                'linked' => false,
                'telegram_user' => $tg['user'],
            ]);
        }

        return response()->json($this->buildStatePayload($account, $tg['user'], $service, $entitlements));
    }

    public function login(
        Request $request,
        TelegramInitDataValidator $validator,
        TelegramMiniAppService $service,
        EntitlementService $entitlements,
        MainBotHandler $botHandler,
    ): JsonResponse {
        $tg = $this->verifyInitData($request, $validator);

        $data = $request->validate([
            'email' => ['required', 'string', 'email'],
            'password' => ['required', 'string'],
        ]);

        $email = Str::lower(trim($data['email']));
        $rateKey = 'tg-login:'.$email.'|'.$request->ip();
        if (RateLimiter::tooManyAttempts($rateKey, 5)) {
            throw ValidationException::withMessages([
                'email' => __('Too many attempts. Try again in :s seconds.', ['s' => RateLimiter::availableIn($rateKey)]),
            ]);
        }

        $user = User::query()->where('email', $email)->first();
        if (! $user || ! Hash::check($data['password'], $user->password)) {
            RateLimiter::hit($rateKey, 60);
            throw ValidationException::withMessages([
                'email' => __('These credentials do not match our records.'),
            ]);
        }

        RateLimiter::clear($rateKey);

        if (! $user->isActive()) {
            throw ValidationException::withMessages([
                'email' => __('This account has been suspended.'),
            ]);
        }

        $account = $service->linkTelegramUser($user, $tg['user'], $tg['user']['id']);
        $this->notifyBotAfterConnect($botHandler, $account, $service, false);

        return response()->json($this->buildStatePayload($account, $tg['user'], $service, $entitlements));
    }

    public function register(
        Request $request,
        TelegramInitDataValidator $validator,
        BusinessRegistrar $registrar,
        TelegramMiniAppService $service,
        EntitlementService $entitlements,
        MainBotHandler $botHandler,
    ): JsonResponse {
        $tg = $this->verifyInitData($request, $validator);

        $rateKey = 'tg-register:'.$request->ip();
        if (RateLimiter::tooManyAttempts($rateKey, 5)) {
            throw ValidationException::withMessages([
                'email' => __('Too many sign-ups from this network. Please try again later.'),
            ]);
        }

        $data = $request->validate([
            'name' => ['required', 'string', 'max:120'],
            'email' => ['required', 'string', 'email:rfc', 'max:190', 'unique:users,email'],
            'phone' => ['nullable', 'string', 'max:32'],
            'password' => ['required', Password::defaults()],
            'business_name' => ['required', 'string', 'max:120'],
            'business_type_id' => ['required', 'exists:business_types,id'],
            'base_currency' => ['nullable', 'in:USD,KHR'],
        ]);

        RateLimiter::hit($rateKey, 3600);

        $locale = str_starts_with(strtolower((string) ($tg['user']['language_code'] ?? 'km')), 'en') ? 'en' : 'km';

        [$user, $business] = DB::transaction(function () use ($data, $registrar, $locale): array {
            $user = User::create([
                'name' => trim($data['name']),
                'email' => Str::lower(trim($data['email'])),
                'phone' => ! empty($data['phone']) ? trim($data['phone']) : null,
                'password' => $data['password'],
                'locale' => $locale,
            ]);

            $business = $registrar->create($user, [
                'name' => trim($data['business_name']),
                'business_type_id' => (int) $data['business_type_id'],
                'phone' => ! empty($data['phone']) ? trim($data['phone']) : null,
                'base_currency' => $data['base_currency'] ?? 'USD',
                'default_locale' => $locale,
            ]);

            return [$user, $business];
        });

        $account = $service->linkTelegramUser($user, $tg['user'], $tg['user']['id'], $business);

        if ($entitlements->allows($business, 'telegram_mini_app')) {
            $service->setPublished($business, $user, true);
        }

        $this->notifyBotAfterConnect($botHandler, $account, $service, true);

        return response()->json($this->buildStatePayload($account->fresh(['user']), $tg['user'], $service, $entitlements), 201);
    }

    public function createBusiness(
        Request $request,
        TelegramInitDataValidator $validator,
        BusinessRegistrar $registrar,
        TelegramMiniAppService $service,
        EntitlementService $entitlements,
    ): JsonResponse {
        [$tg, $account] = $this->requireLinkedAccount($request, $validator);
        $user = $account->user;

        if ($user->memberships()->where('role', 'owner')->count() >= 10) {
            throw ValidationException::withMessages([
                'name' => __('You have reached the maximum number of owned businesses.'),
            ]);
        }

        $data = $request->validate([
            'name' => ['required', 'string', 'max:120'],
            'business_type_id' => ['required', 'exists:business_types,id'],
            'base_currency' => ['nullable', 'in:USD,KHR'],
        ]);

        $business = $registrar->create($user, [
            'name' => trim($data['name']),
            'business_type_id' => (int) $data['business_type_id'],
            'base_currency' => $data['base_currency'] ?? 'USD',
            'default_locale' => $account->preferredLocale(),
        ]);

        $account->forceFill(['active_business_id' => $business->id])->save();
        if ($entitlements->allows($business, 'telegram_mini_app')) {
            $service->setPublished($business, $user, true);
        }

        return response()->json($this->buildStatePayload($account->fresh(['user']), $tg['user'], $service, $entitlements), 201);
    }

    public function selectBusiness(
        Request $request,
        Business $business,
        TelegramInitDataValidator $validator,
        TelegramMiniAppService $service,
        EntitlementService $entitlements,
    ): JsonResponse {
        [$tg, $account] = $this->requireLinkedAccount($request, $validator);
        abort_unless($service->canManageBusiness($account->user, $business), 403);

        $account->forceFill(['active_business_id' => $business->id])->save();

        return response()->json($this->buildStatePayload($account->fresh(['user']), $tg['user'], $service, $entitlements));
    }

    public function updateSettings(
        Request $request,
        Business $business,
        TelegramInitDataValidator $validator,
        TelegramMiniAppService $service,
        EntitlementService $entitlements,
    ): JsonResponse {
        [$tg, $account] = $this->requireLinkedAccount($request, $validator);
        abort_unless($service->canManageBusiness($account->user, $business), 403);

        $data = $request->validate([
            'is_enabled' => ['required', 'boolean'],
            'show_all_products' => ['required', 'boolean'],
            'pickup_enabled' => ['required', 'boolean'],
            'delivery_enabled' => ['required', 'boolean'],
            'takeaway_enabled' => ['required', 'boolean'],
            'button_text_en' => ['nullable', 'string', 'max:64'],
            'button_text_km' => ['nullable', 'string', 'max:64'],
            'welcome_message_en' => ['nullable', 'string', 'max:600'],
            'welcome_message_km' => ['nullable', 'string', 'max:600'],
        ]);

        $service->updateSettings($business, $account->user, $data);

        return response()->json($this->buildStatePayload($account->fresh(['user']), $tg['user'], $service, $entitlements));
    }

    public function connectCustomBot(
        Request $request,
        Business $business,
        TelegramInitDataValidator $validator,
        TelegramMiniAppService $service,
        EntitlementService $entitlements,
    ): JsonResponse {
        [$tg, $account] = $this->requireLinkedAccount($request, $validator);
        abort_unless($service->canManageBusiness($account->user, $business), 403);

        $data = $request->validate([
            'custom_bot_token' => ['required', 'string', 'max:120'],
        ]);

        $res = $service->connectCustomBot($business, $account->user, $data['custom_bot_token']);

        return response()->json($this->buildStatePayload($account->fresh(['user']), $tg['user'], $service, $entitlements) + [
            'webhook_synced' => $res['webhook_synced'],
            'warning' => $res['warning'],
        ]);
    }

    public function syncCustomBot(
        Request $request,
        Business $business,
        TelegramInitDataValidator $validator,
        TelegramMiniAppService $service,
        EntitlementService $entitlements,
    ): JsonResponse {
        [$tg, $account] = $this->requireLinkedAccount($request, $validator);
        abort_unless($service->canManageBusiness($account->user, $business), 403);

        $miniApp = $service->forBusiness($business);
        $res = $service->syncCustomBot($business, $miniApp);

        return response()->json($this->buildStatePayload($account->fresh(['user']), $tg['user'], $service, $entitlements) + [
            'webhook_synced' => $res['ok'],
            'warning' => $res['warning'],
        ]);
    }

    public function disconnectCustomBot(
        Request $request,
        Business $business,
        TelegramInitDataValidator $validator,
        TelegramMiniAppService $service,
        EntitlementService $entitlements,
    ): JsonResponse {
        [$tg, $account] = $this->requireLinkedAccount($request, $validator);
        abort_unless($service->canManageBusiness($account->user, $business), 403);

        $service->disconnectCustomBot($business, $account->user);

        return response()->json($this->buildStatePayload($account->fresh(['user']), $tg['user'], $service, $entitlements));
    }

    public function disconnectAccount(
        Request $request,
        TelegramInitDataValidator $validator,
        TelegramMiniAppService $service,
    ): JsonResponse {
        [$tg, $account] = $this->requireLinkedAccount($request, $validator);
        $service->unlinkTelegramUser($account);

        return response()->json([
            'linked' => false,
            'telegram_user' => $tg['user'],
        ]);
    }

    public function listProducts(
        Request $request,
        Business $business,
        TelegramInitDataValidator $validator,
    ): JsonResponse {
        [, $account] = $this->requireLinkedAccount($request, $validator);
        abort_unless($account->user->canInBusiness('products.view', $business), 403);

        return response()->json($this->buildProductsPayload($business));
    }

    public function createProduct(
        Request $request,
        Business $business,
        TelegramInitDataValidator $validator,
        ProductService $products,
        TelegramMiniAppService $service,
    ): JsonResponse {
        [, $account] = $this->requireLinkedAccount($request, $validator);
        abort_unless($account->user->canInBusiness('products.manage', $business), 403);

        $data = $request->validate([
            'name_en' => ['required', 'string', 'max:120'],
            'name_km' => ['nullable', 'string', 'max:120'],
            'price' => ['required', 'regex:/^[0-9]+([.,][0-9]{1,2})?$/'],
            'product_category_id' => ['nullable', 'integer'],
            'show_on_menu' => ['nullable', 'boolean'],
            'is_available' => ['nullable', 'boolean'],
        ]);

        $price = str_replace(',', '', (string) $data['price']);

        app(CurrentBusiness::class)->runAs($business, function () use ($products, $business, $data, $price, $account): void {
            $products->save($business, null, [
                'name_en' => trim($data['name_en']),
                'name_km' => ! empty($data['name_km']) ? trim((string) $data['name_km']) : null,
                'product_category_id' => $data['product_category_id'] ?? null,
                'type' => 'goods',
                'is_available' => (bool) ($data['is_available'] ?? true),
                'show_on_menu' => (bool) ($data['show_on_menu'] ?? true),
                'track_stock' => false,
                'variants' => [['price' => $price]],
            ], $account->user);
        });

        $miniApp = $service->forBusiness($business);

        return response()->json($this->buildProductsPayload($business) + [
            'product_count' => $service->visibleProductCount($business, $miniApp),
        ], 201);
    }

    public function updateProduct(
        Request $request,
        Business $business,
        int $productId,
        TelegramInitDataValidator $validator,
        TelegramMiniAppService $service,
        AuditLogger $audit,
    ): JsonResponse {
        [, $account] = $this->requireLinkedAccount($request, $validator);
        abort_unless($account->user->canInBusiness('products.manage', $business), 403);

        $product = Product::withoutGlobalScopes()
            ->where('business_id', $business->id)
            ->whereNull('archived_at')
            ->with(['variants' => fn ($q) => $q->withoutGlobalScopes()->where('is_active', true)->orderBy('sort')])
            ->findOrFail($productId);

        $data = $request->validate([
            'name_en' => ['sometimes', 'required', 'string', 'max:120'],
            'name_km' => ['nullable', 'string', 'max:120'],
            'price' => ['sometimes', 'required', 'regex:/^[0-9]+([.,][0-9]{1,2})?$/'],
            'is_available' => ['sometimes', 'boolean'],
            'show_on_menu' => ['sometimes', 'boolean'],
        ]);

        if (array_key_exists('name_en', $data)) {
            $product->name_en = trim($data['name_en']);
        }
        if (array_key_exists('name_km', $data)) {
            $product->name_km = trim((string) ($data['name_km'] ?? '')) ?: null;
        }
        if (array_key_exists('is_available', $data)) {
            $product->is_available = (bool) $data['is_available'];
        }
        if (array_key_exists('show_on_menu', $data)) {
            $product->show_on_menu = (bool) $data['show_on_menu'];
        }
        $product->save();

        if (array_key_exists('price', $data)) {
            $variant = $product->variants->firstWhere('is_default', true) ?? $product->variants->first();
            if ($variant) {
                try {
                    $minor = Money::parse(str_replace(',', '', (string) $data['price']), $business->base_currency);
                } catch (\InvalidArgumentException) {
                    throw ValidationException::withMessages(['price' => __('Enter a valid price.')]);
                }
                if ($minor < 0) {
                    throw ValidationException::withMessages(['price' => __('Prices cannot be negative.')]);
                }
                $variant->forceFill(['price_minor' => $minor])->save();
            }
        }

        $audit->business('product.updated', $product, ['via' => 'telegram_mini_app'], $business->id);
        $miniApp = $service->forBusiness($business);

        return response()->json($this->buildProductsPayload($business) + [
            'product_count' => $service->visibleProductCount($business, $miniApp),
        ]);
    }

    /** @return array<string, mixed> */
    private function buildProductsPayload(Business $business): array
    {
        $categories = ProductCategory::withoutGlobalScopes()
            ->where('business_id', $business->id)
            ->whereNull('deleted_at')
            ->orderBy('sort')
            ->get();

        $products = Product::withoutGlobalScopes()
            ->where('business_id', $business->id)
            ->whereNull('archived_at')
            ->with([
                'category' => fn ($q) => $q->withoutGlobalScopes(),
                'variants' => fn ($q) => $q->withoutGlobalScopes()->where('is_active', true)->orderBy('sort'),
            ])
            ->orderBy('sort')
            ->orderByDesc('id')
            ->limit(100)
            ->get();

        return [
            'categories' => $categories->map(fn (ProductCategory $c) => [
                'id' => $c->id,
                'name_en' => $c->name_en,
                'name_km' => $c->name_km,
            ])->values()->all(),
            'products' => $products->map(function (Product $p) use ($business): array {
                $v = $p->variants->firstWhere('is_default', true) ?? $p->variants->first();
                $minor = $v?->price_minor ?? 0;

                return [
                    'id' => $p->id,
                    'name_en' => $p->name_en,
                    'name_km' => $p->name_km ?? '',
                    'category_name' => $p->category?->name_en,
                    'image_url' => $p->imageUrl(),
                    'is_available' => (bool) $p->is_available,
                    'show_on_menu' => (bool) $p->show_on_menu,
                    'price_minor' => $minor,
                    'price_decimal' => Money::toDecimalString($minor, $business->base_currency),
                    'price_formatted' => money($minor, $business->base_currency),
                ];
            })->values()->all(),
        ];
    }

    /**
     * @return array{user: array{id: int, first_name: string, last_name: ?string, username: ?string, language_code: ?string}, auth_date: int, start_param: ?string, query_id: ?string}
     */
    private function verifyInitData(Request $request, TelegramInitDataValidator $validator): array
    {
        $raw = (string) ($request->header('X-Telegram-Init-Data') ?: $request->input('init_data', ''));
        $verified = $validator->validate($raw);
        if (! $verified) {
            abort(401, __('Invalid Telegram session. Please reopen this page from the KBI Telegram bot.'));
        }

        return $verified;
    }

    /**
     * @return array{0: array<string, mixed>, 1: TelegramAccount}
     */
    private function requireLinkedAccount(Request $request, TelegramInitDataValidator $validator): array
    {
        $tg = $this->verifyInitData($request, $validator);
        $account = TelegramAccount::query()
            ->with('user')
            ->where('telegram_user_id', $tg['user']['id'])
            ->first();

        if (! $account || ! $account->user || ! $account->user->isActive()) {
            abort(403, __('Your Telegram account is not connected to an active KBI account.'));
        }

        return [$tg, $account];
    }

    /**
     * @param  array<string, mixed>  $tgUser
     * @return array<string, mixed>
     */
    private function buildStatePayload(
        TelegramAccount $account,
        array $tgUser,
        TelegramMiniAppService $service,
        EntitlementService $entitlements,
    ): array {
        $user = $account->user;
        $activeBusiness = $service->resolveActiveBusiness($account);
        $businesses = $service->manageableBusinesses($user);

        return [
            'linked' => true,
            'telegram_user' => $tgUser,
            'user' => [
                'id' => $user->id,
                'name' => $user->name,
                'email' => $user->email,
            ],
            'active_business_id' => $activeBusiness?->id,
            'businesses' => $businesses->map(function (Business $b) use ($user, $service, $entitlements): array {
                $miniApp = $service->forBusiness($b);

                return [
                    'id' => $b->id,
                    'slug' => $b->slug,
                    'name' => $b->name,
                    'name_km' => $b->name_km,
                    'base_currency' => $b->base_currency,
                    'logo_url' => $b->logoUrl(),
                    'allowed' => $entitlements->allows($b, 'telegram_mini_app'),
                    'can_manage_products' => $user->canInBusiness('products.manage', $b),
                    'product_count' => $service->visibleProductCount($b, $miniApp),
                    'total_products' => $b->products()->withoutGlobalScopes()->where('business_id', $b->id)->whereNull('archived_at')->count(),
                    'is_food_or_cafe' => TelegramMiniApp::isFoodOrCafe($b),
                    'host_bot' => $miniApp->hasCustomBot() ? '@'.$miniApp->custom_bot_username : ('@'.TelegramMiniApp::hostBotUsername()),
                    'mini_app' => [
                        'is_enabled' => $miniApp->is_enabled,
                        'mode' => $miniApp->mode,
                        'show_all_products' => $miniApp->includesAllProducts($b),
                        'pickup_enabled' => $miniApp->pickup_enabled,
                        'delivery_enabled' => $miniApp->delivery_enabled,
                        'takeaway_enabled' => $miniApp->takeaway_enabled,
                        'button_text_en' => $miniApp->button_text_en,
                        'button_text_km' => $miniApp->button_text_km,
                        'welcome_message_en' => $miniApp->welcome_message_en ?? '',
                        'welcome_message_km' => $miniApp->welcome_message_km ?? '',
                        'has_custom_bot' => $miniApp->hasCustomBot(),
                        'custom_bot_username' => $miniApp->custom_bot_username,
                        'custom_bot_name' => $miniApp->custom_bot_name,
                        'webhook_registered' => $miniApp->webhook_registered_at !== null,
                    ],
                    'links' => [
                        'primary' => $miniApp->primaryShareUrl($b),
                        'direct_mini_app' => $miniApp->directMiniAppUrl($b),
                        'shared_bot' => $miniApp->sharedBotLink($b),
                        'custom_bot' => $miniApp->customBotLink(),
                        'shop_web' => route('telegram.shop', $b->slug),
                        'portal_products' => route('app.products'),
                        'portal_dashboard' => route('app.dashboard'),
                    ],
                ];
            })->values()->all(),
        ];
    }

    private function notifyBotAfterConnect(
        MainBotHandler $botHandler,
        TelegramAccount $account,
        TelegramMiniAppService $service,
        bool $newlyRegistered = false,
    ): void {
        $token = (string) config('services.telegram.bot_token');
        if ($token === '') {
            return;
        }
        $locale = $account->preferredLocale();
        $business = $service->resolveActiveBusiness($account);
        $miniApp = $business ? $service->forBusiness($business) : null;

        if ($newlyRegistered && $business && $miniApp && $miniApp->is_enabled) {
            $banner = $locale === 'km'
                ? '✓ ហាង Telegram Mini App របស់អ្នកបើកដំណើរការហើយ'
                : '✓ Your Telegram Mini App is live';
        } else {
            $banner = $locale === 'km'
                ? '✓ បានភ្ជាប់គណនី KBI ហើយ'
                : '✓ KBI account connected';
        }

        $botHandler->sendOwnerDashboard($token, (int) $account->chat_id, $account, $locale, null, $banner);
    }
}
