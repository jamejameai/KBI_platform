<?php

namespace App\Http\Controllers\Telegram;

use App\Http\Controllers\Controller;
use App\Models\Business;
use App\Models\Order;
use App\Models\Product;
use App\Models\ProductCategory;
use App\Models\TelegramMiniApp;
use App\Services\EntitlementService;
use App\Services\OrderService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Validation\ValidationException;
use Illuminate\View\View;

class StorefrontMiniAppController extends Controller
{
    public function launch(Request $request, EntitlementService $entitlements): RedirectResponse|View
    {
        $param = trim((string) ($request->query('tgWebAppStartParam') ?: $request->query('startapp', '')));

        if (str_starts_with($param, 'shop_')) {
            $slug = substr($param, 5);
            if (preg_match('/^[A-Za-z0-9-]+$/', $slug)) {
                $business = Business::query()->where('slug', $slug)->first();
                if ($business) {
                    return $this->shop($request, $business, $entitlements);
                }

                abort(404);
            }
        }

        if ($param === 'connect') {
            return redirect()->route('telegram.connect');
        }

        $lang = $request->query('lang');
        if (in_array($lang, ['en', 'km'], true)) {
            app()->setLocale($lang);
        }

        $shops = Business::query()
            ->where('status', 'active')
            ->whereHas('telegramMiniApp', fn ($q) => $q->withoutGlobalScopes()->where('is_enabled', true))
            ->with(['telegramMiniApp' => fn ($q) => $q->withoutGlobalScopes()])
            ->orderByDesc('updated_at')
            ->limit(24)
            ->get()
            ->filter(fn (Business $b) => $entitlements->allows($b, 'telegram_mini_app'))
            ->values();

        return view('telegram.launch', [
            'shopBaseUrl' => rtrim(url('/tg/shop'), '/'),
            'connectUrl' => route('telegram.connect'),
            'shops' => $shops,
        ]);
    }

    public function shop(
        Request $request,
        Business $business,
        EntitlementService $entitlements,
    ): View {
        abort_if($business->status !== 'active', 404);

        $lang = $request->query('lang');
        if (in_array($lang, ['en', 'km'], true)) {
            app()->setLocale($lang);
        } elseif (! session()->has('locale')) {
            app()->setLocale($business->default_locale ?: 'km');
        }

        $miniApp = TelegramMiniApp::withoutGlobalScopes()
            ->where('business_id', $business->id)
            ->first();

        $isMember = (bool) auth()->user()?->membershipFor($business);
        $allowed = $entitlements->allows($business, 'telegram_mini_app');
        $isLive = $miniApp !== null && $miniApp->is_enabled && $allowed;

        if (! $isLive && ! $isMember) {
            abort(response()->view('telegram.unavailable', ['business' => $business], 404));
        }

        $isFoodOrCafe = TelegramMiniApp::isFoodOrCafe($business);
        $showAll = $miniApp ? $miniApp->includesAllProducts($business) : (! $business->hasCapability('menu') || $isFoodOrCafe);

        $categories = ProductCategory::withoutGlobalScopes()
            ->where('business_id', $business->id)
            ->when(! $showAll, fn ($q) => $q->where('show_on_menu', true))
            ->whereNull('deleted_at')
            ->orderBy('sort')
            ->get();

        $products = Product::withoutGlobalScopes()
            ->where('business_id', $business->id)
            ->whereNull('archived_at')
            ->when(! $showAll, fn ($q) => $q->where('show_on_menu', true))
            ->with([
                'variants' => fn ($q) => $q->withoutGlobalScopes()->where('is_active', true)->orderBy('sort'),
                'modifierGroups' => fn ($q) => $q->withoutGlobalScopes()->with([
                    'options' => fn ($q) => $q->withoutGlobalScopes()->orderBy('sort'),
                ]),
            ])
            ->orderBy('sort')
            ->orderBy('name_en')
            ->get();

        $km = app()->getLocale() === 'km';
        $pick = fn ($m, string $f = 'name') => $km
            ? ($m->{$f.'_km'} ?: $m->{$f.'_en'})
            : ($m->{$f.'_en'} ?: $m->{$f.'_km'});

        $menu = $products->filter(fn ($p) => $p->variants->isNotEmpty())->map(fn ($p) => [
            'id' => $p->id,
            'category' => $categories->contains('id', $p->product_category_id) ? $p->product_category_id : 0,
            'name' => $pick($p),
            'alt' => $km ? $p->name_en : $p->name_km,
            'description' => $pick($p, 'description'),
            'image' => $p->imageUrl(),
            'available' => $p->is_available,
            'on_menu' => (bool) $p->show_on_menu,
            'variants' => $p->variants->map(fn ($v) => [
                'id' => $v->id,
                'name' => $v->is_default && $p->variants->count() === 1 ? '' : $pick($v),
                'price' => $v->price_minor,
            ])->values()->all(),
            'groups' => $p->modifierGroups->map(fn ($g) => [
                'id' => $g->id,
                'name' => $pick($g),
                'min' => $g->min_select,
                'max' => max($g->max_select, $g->min_select),
                'options' => $g->options->map(fn ($o) => [
                    'id' => $o->id,
                    'name' => $pick($o),
                    'delta' => $o->price_delta_minor,
                    'default' => $o->is_default,
                    'available' => $o->is_available,
                ])->values()->all(),
            ])->values()->all(),
        ])->values()->all();

        $menuCollection = collect($menu);
        $hasCombinedCatalog = $isFoodOrCafe
            && $menuCollection->contains('on_menu', true)
            && $menuCollection->contains('on_menu', false);
        $cats = $categories
            ->filter(fn ($c) => $menuCollection->contains('category', $c->id))
            ->map(fn ($c) => ['id' => $c->id, 'name' => $pick($c)])
            ->values();
        if ($menuCollection->contains('category', 0)) {
            $cats->push(['id' => 0, 'name' => __('Other')]);
        }

        $fulfillments = $miniApp ? $miniApp->enabledFulfillments() : ['pickup', 'takeaway'];
        $cur = config("kbi.currencies.{$business->base_currency}");

        return view('telegram.shop', [
            'b' => $business,
            'miniApp' => $miniApp,
            'preview' => ! $isLive && $isMember,
            'canOrder' => $isLive && count($fulfillments) > 0,
            'isFoodOrCafe' => $isFoodOrCafe,
            'hasCombinedCatalog' => $hasCombinedCatalog,
            'menu' => $menu,
            'cats' => $cats->all(),
            'fulfillments' => $fulfillments,
            'currency' => [
                'code' => $business->base_currency,
                'decimals' => $cur['decimals'],
                'symbol' => $cur['symbol'],
                'after' => $cur['symbol_after'],
            ],
            'methods' => collect($business->enabledPaymentMethods())
                ->map(fn ($m) => __(config("kbi.payment_methods.$m.label")))
                ->all(),
            'cartKey' => 'kbi-tg-cart:'.$business->id,
            'orderEndpoint' => route('telegram.shop.order', $business->slug),
            'statusBaseUrl' => rtrim(url('/tg/order'), '/'),
        ]);
    }

    public function placeOrder(Request $request, Business $business, OrderService $orders): JsonResponse
    {
        abort_if($business->status !== 'active', 404);

        $limitKey = 'tg-order:'.$request->ip();
        if (RateLimiter::tooManyAttempts($limitKey, config('kbi.public_order_rate_per_minute'))) {
            return response()->json([
                'error' => __('Too many orders from this device. Please wait a minute.'),
            ], 429);
        }

        $rawItems = $request->input('items', []);
        if (! is_array($rawItems)) {
            return response()->json(['error' => __('Your cart is empty.')], 422);
        }

        // Only whitelisted fields reach the order engine; any client-sent prices are ignored.
        $cleanItems = array_map(fn ($i) => [
            'variant_id' => (int) (is_array($i) ? ($i['variant_id'] ?? 0) : 0),
            'quantity' => (int) (is_array($i) ? ($i['quantity'] ?? 0) : 0),
            'modifiers' => array_map('intval', array_slice(is_array($i) ? (array) ($i['modifiers'] ?? []) : [], 0, 30)),
            'note' => is_array($i) && is_string($i['note'] ?? null) ? $i['note'] : null,
        ], array_slice($rawItems, 0, 100));

        $details = is_array($request->input('details')) ? $request->input('details') : [];
        $key = is_string($request->input('idempotency_key')) ? $request->input('idempotency_key') : null;

        $input = [
            'items' => $cleanItems,
            'idempotency_key' => $key,
            'fulfillment' => is_string($details['fulfillment'] ?? null) ? $details['fulfillment'] : null,
            'customer_name' => is_string($details['name'] ?? null) ? $details['name'] : null,
            'customer_phone' => is_string($details['phone'] ?? null) ? $details['phone'] : null,
            'delivery_address' => is_string($details['address'] ?? null) ? $details['address'] : null,
            'note' => is_string($details['note'] ?? null) ? $details['note'] : null,
        ];

        RateLimiter::hit($limitKey, 60);

        try {
            $order = $orders->place($business, $input, 'telegram');
        } catch (ValidationException $e) {
            return response()->json([
                'error' => (string) collect($e->errors())->flatten()->first(),
            ], 422);
        }

        $order->load(['items' => fn ($q) => $q->withoutGlobalScopes()->with('modifiers'), 'business.type']);

        return response()->json([
            'ok' => true,
            'order' => $this->serializeOrder($order),
        ], 201);
    }

    public function orderStatus(Request $request, string $token): JsonResponse
    {
        $order = Order::withoutGlobalScopes()
            ->where('tracking_token', $token)
            ->with([
                'items' => fn ($q) => $q->withoutGlobalScopes()->with('modifiers'),
                'business.type',
            ])
            ->first();

        if (! $order) {
            return response()->json(['error' => __('Order not found.')], 404);
        }

        $lang = $request->query('lang');
        if (in_array($lang, ['en', 'km'], true)) {
            app()->setLocale($lang);
        } else {
            app()->setLocale($order->business->default_locale ?: 'km');
        }

        return response()->json([
            'ok' => true,
            'order' => $this->serializeOrder($order),
        ]);
    }

    /** @return array<string, mixed> */
    private function serializeOrder(Order $order): array
    {
        $order->loadMissing('business.type');
        $isDelivery = $order->fulfillment === 'delivery';
        $hasKitchen = $order->business->hasCapability('kitchen');
        $v = $order->status->value;

        if ($isDelivery) {
            $steps = [
                ['key' => 'sent', 'label' => __('Order sent')],
                ['key' => 'confirmed', 'label' => __('Confirmed')],
                ['key' => 'delivery', 'label' => __('Waiting for delivery')],
                ['key' => 'done', 'label' => __('Delivered')],
            ];
            $rank = match ($v) {
                'new' => 0,
                'accepted', 'preparing' => 1,
                'ready', 'served' => 2,
                'completed' => 3,
                default => -1,
            };
            $headline = match ($v) {
                'new' => __('Waiting for shop to confirm'),
                'accepted', 'preparing' => __('Confirmed · Preparing for delivery'),
                'ready', 'served' => __('Waiting for delivery'),
                'completed' => __('Delivered'),
                default => $order->status->label(),
            };
        } elseif ($hasKitchen) {
            $steps = [
                ['key' => 'sent', 'label' => __('Order sent')],
                ['key' => 'preparing', 'label' => __('Preparing')],
                ['key' => 'ready', 'label' => __('Ready for pickup')],
                ['key' => 'done', 'label' => __('Completed')],
            ];
            $rank = match ($v) {
                'new' => 0,
                'accepted', 'preparing' => 1,
                'ready', 'served' => 2,
                'completed' => 3,
                default => -1,
            };
            $headline = match ($v) {
                'new' => __('Waiting for shop to confirm'),
                'accepted', 'preparing' => __('Confirmed · Preparing your order'),
                'ready', 'served' => __('Ready for pickup'),
                'completed' => __('Completed'),
                default => $order->status->label(),
            };
        } else {
            $steps = [
                ['key' => 'sent', 'label' => __('Order sent')],
                ['key' => 'waiting', 'label' => __('Confirmed · Waiting')],
                ['key' => 'done', 'label' => __('Completed')],
            ];
            $rank = match ($v) {
                'new' => 0,
                'accepted', 'preparing', 'ready', 'served' => 1,
                'completed' => 2,
                default => -1,
            };
            $headline = match ($v) {
                'new' => __('Waiting for shop to confirm'),
                'ready', 'served' => __('Ready for pickup'),
                'accepted', 'preparing' => __('Confirmed · Waiting for pickup'),
                'completed' => __('Completed'),
                default => $order->status->label(),
            };
        }

        return [
            'display_number' => $order->displayNumber(),
            'tracking_token' => $order->tracking_token,
            'tracking_enabled' => (bool) $order->business->order_tracking_enabled,
            'status' => $v,
            'status_label' => $order->status->label(),
            'customer_headline' => $headline,
            'steps' => $steps,
            'status_rank' => $rank,
            'is_open' => $order->status->isOpen(),
            'fulfillment' => $order->fulfillment,
            'fulfillment_label' => __('fulfillment.'.$order->fulfillment),
            'payment_status' => $order->payment_status,
            'payment_status_label' => __('payment_status.'.$order->payment_status),
            'currency' => $order->currency,
            'total_minor' => $order->total_minor,
            'total_formatted' => money($order->total_minor, $order->currency),
            'items' => $order->items->map(fn ($item) => [
                'quantity' => $item->quantity,
                'name' => $item->name(),
                'modifiers' => $item->modifiers->map(fn ($m) => $m->name())->values()->all(),
                'line_total_formatted' => money($item->line_total_minor, $order->currency),
            ])->values()->all(),
        ];
    }
}
