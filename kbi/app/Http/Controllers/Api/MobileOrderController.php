<?php

namespace App\Http\Controllers\Api;

use App\Enums\OrderStatus;
use App\Http\Controllers\Controller;
use App\Models\Business;
use App\Models\BusinessType;
use App\Models\MobileApiToken;
use App\Models\Order;
use App\Models\User;
use App\Services\AuditLogger;
use App\Services\BusinessRegistrar;
use App\Services\ImageOptimizer;
use App\Services\OrderService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Str;
use Illuminate\Validation\Rules\Password;
use Illuminate\Validation\ValidationException;
use Throwable;

/**
 * Stateless JSON API that connects the KBI Flutter Mobile App (and portal live alert
 * poller) to real-time customer orders placed via Telegram Mini App, QR Digital Menu,
 * and Online Store.
 */
class MobileOrderController extends Controller
{
    public function login(Request $request, AuditLogger $audit): JsonResponse
    {
        $data = $request->validate([
            'email' => ['required', 'email'],
            'password' => ['required', 'string'],
            'device_name' => ['nullable', 'string', 'max:120'],
        ]);

        $user = User::query()->where('email', Str::lower(trim($data['email'])))->first();
        if (! $user || ! $user->isActive() || ! Hash::check($data['password'], (string) $user->password)) {
            return response()->json([
                'message' => __('Invalid email or password.'),
            ], 422);
        }

        return $this->startSession($user, $data['device_name'] ?? null, $audit);
    }

    /** Same sign-up as the web page (3 steps there, one request here), plus an optional shop logo. */
    public function register(Request $request, BusinessRegistrar $registrar, ImageOptimizer $images, AuditLogger $audit): JsonResponse
    {
        // Shared with the web form: five new accounts per network per hour.
        $key = 'register:'.$request->ip();
        if (RateLimiter::tooManyAttempts($key, 5)) {
            return response()->json(['message' => __('Too many sign-ups from this network. Please try again later.')], 429);
        }

        $data = $request->validate([
            'business_name' => ['required', 'string', 'max:120'],
            'business_type' => ['required', 'string', 'exists:business_types,key'],
            'name' => ['required', 'string', 'max:120'],
            'phone' => ['nullable', 'string', 'max:32'],
            'email' => ['required', 'string', 'email:rfc', 'max:190'],
            'password' => ['required', Password::defaults()],
            'locale' => ['nullable', 'in:km,en'],
            'logo' => ['nullable', 'image', 'mimes:jpg,jpeg,png,webp', 'max:2048'],
            'device_name' => ['nullable', 'string', 'max:120'],
        ]);
        if (User::query()->where('email', Str::lower($data['email']))->exists()) {
            return response()->json(['message' => __('This email already has an account.'), 'code' => 'email_taken'], 422);
        }
        RateLimiter::hit($key, 3600);

        $user = $registrar->signUp([
            ...$data,
            'business_type_id' => BusinessType::query()->where('key', $data['business_type'])->value('id'),
            'locale' => $data['locale'] ?? 'km',
        ]);

        if ($request->hasFile('logo')) {
            // The account exists by now: a logo that cannot be stored must not fail the sign-up.
            try {
                $business = Business::query()->findOrFail($user->current_business_id);
                $business->logo_path = $images->storePublic($request->file('logo'), "logos/{$business->id}", 400);
                $business->save();
            } catch (Throwable $e) {
                report($e);
            }
        }

        return $this->startSession($user, $data['device_name'] ?? null, $audit, 201);
    }

    private function startSession(User $user, ?string $deviceName, AuditLogger $audit, int $status = 200): JsonResponse
    {
        $businesses = $this->viewableBusinesses($user);
        $activeBusiness = $businesses->firstWhere('id', $user->current_business_id) ?? $businesses->first();

        $plain = Str::random(64);
        MobileApiToken::query()->create([
            'user_id' => $user->id,
            'business_id' => $activeBusiness?->id,
            'device_name' => Str::limit(trim((string) ($deviceName ?? 'KBI Mobile')), 120, '') ?: 'KBI Mobile',
            'token_hash' => hash('sha256', $plain),
            'last_used_at' => now(),
            'expires_at' => now()->addDays(90),
        ]);

        $audit->security('mobile.token_issued', ['device' => $deviceName ?? 'KBI Mobile'], $user->id);

        return response()->json([
            'ok' => true,
            'token' => $plain,
            'user' => [
                'id' => $user->id,
                'name' => $user->name,
                'email' => $user->email,
            ],
            'active_business_id' => $activeBusiness?->id,
            'businesses' => $businesses->map(fn (Business $b) => [
                'id' => $b->id,
                'slug' => $b->slug,
                'name' => $b->name,
                'name_km' => $b->name_km,
                'base_currency' => $b->base_currency,
                'type' => $b->type?->key,
                'phone' => $b->phone,
                'logo_url' => $b->logoUrl(),
            ])->values()->all(),
        ], $status);
    }

    public function logout(Request $request): JsonResponse
    {
        $token = $this->resolveToken($request);
        if ($token) {
            $token->delete();
        }

        return response()->json(['ok' => true]);
    }

    public function orders(Request $request): JsonResponse
    {
        [$token, $user] = $this->requireAuth($request);
        $business = $this->resolveBusiness($request, $token, $user);

        if (! $business) {
            return response()->json([
                'ok' => true,
                'business' => null,
                'orders' => [],
                'server_time' => now()->toIso8601String(),
            ]);
        }

        $sinceRaw = $request->query('since');
        $since = is_string($sinceRaw) && $sinceRaw !== '' ? Carbon::make($sinceRaw) : null;

        $query = Order::withoutGlobalScopes()
            ->where('business_id', $business->id)
            ->whereIn('channel', ['telegram', 'qr', 'online'])
            ->with([
                'items' => fn ($q) => $q->withoutGlobalScopes()->with('modifiers'),
                'table' => fn ($q) => $q->withoutGlobalScopes(),
                'history',
                'business',
            ]);

        if ($since) {
            $query->where(function ($q) use ($since): void {
                $q->whereIn('status', ['new', 'accepted', 'preparing', 'ready', 'served'])
                    ->orWhere('updated_at', '>=', $since);
            });
        } else {
            $query->where(function ($q): void {
                $q->whereIn('status', ['new', 'accepted', 'preparing', 'ready', 'served'])
                    ->orWhere('created_at', '>=', now()->subHours(24));
            });
        }

        $orders = $query->orderByDesc('id')->limit(50)->get();

        return response()->json([
            'ok' => true,
            'business' => [
                'id' => $business->id,
                'slug' => $business->slug,
                'name' => $business->name,
                'name_km' => $business->name_km,
                'base_currency' => $business->base_currency,
            ],
            'orders' => $orders->map(fn (Order $o) => $this->serializeOrder($o))->values()->all(),
            'server_time' => now()->toIso8601String(),
        ]);
    }

    public function updateStatus(Request $request, int $orderId, OrderService $orders): JsonResponse
    {
        [, $user] = $this->requireAuth($request);

        $order = Order::withoutGlobalScopes()
            ->with(['business', 'items' => fn ($q) => $q->withoutGlobalScopes()->with('modifiers'), 'table' => fn ($q) => $q->withoutGlobalScopes(), 'history'])
            ->findOrFail($orderId);

        abort_unless($user->canInBusiness('orders.manage', $order->business), 403);

        $data = $request->validate([
            'status' => ['required', 'string'],
            'note' => ['nullable', 'string', 'max:250'],
        ]);

        $mapped = $data['status'] === 'newOrder' ? 'new' : $data['status'];
        $target = OrderStatus::tryFrom($mapped);
        if (! $target) {
            return response()->json(['message' => __('Invalid order status.')], 422);
        }

        try {
            $updated = $orders->transition($order, $target, $user, $data['note'] ?? null);
        } catch (ValidationException $e) {
            return response()->json([
                'message' => (string) collect($e->errors())->flatten()->first(),
            ], 422);
        }

        $updated->load([
            'items' => fn ($q) => $q->withoutGlobalScopes()->with('modifiers'),
            'table' => fn ($q) => $q->withoutGlobalScopes(),
            'history',
            'business',
        ]);

        return response()->json([
            'ok' => true,
            'order' => $this->serializeOrder($updated),
        ]);
    }

    /** Authenticated web portal JSON feed for live browser sound & modern toast notifications. */
    public function portalAlerts(Request $request): JsonResponse
    {
        $business = tenant();
        $orders = Order::query()
            ->where('business_id', $business->id)
            ->whereIn('channel', ['telegram', 'qr', 'online'])
            ->where('status', OrderStatus::New)
            ->with([
                'items' => fn ($q) => $q->withoutGlobalScopes()->with('modifiers'),
                'table' => fn ($q) => $q->withoutGlobalScopes(),
                'business',
            ])
            ->orderByDesc('id')
            ->limit(10)
            ->get();

        return response()->json([
            'ok' => true,
            'orders' => $orders->map(function (Order $o): array {
                $summary = $o->items->take(3)
                    ->map(fn ($i) => $i->quantity.'× '.$i->name())
                    ->implode(', ');
                if ($o->items->count() > 3) {
                    $summary .= ' +'.($o->items->count() - 3);
                }

                return [
                    'id' => $o->id,
                    'display_number' => $o->displayNumber(),
                    'channel' => $o->channel,
                    'channel_label' => __('order_channel.'.$o->channel),
                    'fulfillment' => $o->fulfillment,
                    'fulfillment_label' => __('fulfillment.'.$o->fulfillment),
                    'customer' => $o->table
                        ? __('Table :t', ['t' => $o->table->name])
                        : ($o->customer_name ?: __('Customer')),
                    'phone' => $o->customer_phone,
                    'summary' => $summary,
                    'item_count' => (int) $o->items->sum('quantity'),
                    'total_formatted' => money($o->total_minor, $o->currency),
                    'url' => route('app.orders.show', $o),
                    'accept_url' => route('app.orders.quick_accept', $o),
                    'created_at' => $o->created_at?->toIso8601String(),
                ];
            })->values()->all(),
        ]);
    }

    public function portalQuickAccept(Order $order, OrderService $orders): JsonResponse
    {
        $user = auth()->user();
        $business = tenant();
        abort_unless((int) $order->business_id === (int) $business->id, 404);
        abort_unless($user->canInBusiness('orders.manage', $business), 403);

        try {
            $orders->transition($order, OrderStatus::Accepted, $user);
        } catch (ValidationException $e) {
            return response()->json([
                'ok' => false,
                'message' => (string) collect($e->errors())->flatten()->first(),
            ], 422);
        }

        return response()->json(['ok' => true, 'status' => 'accepted']);
    }

    /** @return array{0: MobileApiToken, 1: User} */
    private function requireAuth(Request $request): array
    {
        $token = $this->resolveToken($request);
        if (! $token || $token->isExpired() || ! $token->user || ! $token->user->isActive()) {
            abort(response()->json(['message' => __('Unauthenticated.')], 401));
        }

        if (! $token->last_used_at || $token->last_used_at->lt(now()->subMinutes(5))) {
            $token->forceFill(['last_used_at' => now()])->saveQuietly();
        }

        return [$token, $token->user];
    }

    private function resolveToken(Request $request): ?MobileApiToken
    {
        $raw = (string) $request->bearerToken();
        if ($raw === '') {
            return null;
        }

        return MobileApiToken::query()
            ->with('user')
            ->where('token_hash', hash('sha256', $raw))
            ->first();
    }

    private function resolveBusiness(Request $request, MobileApiToken $token, User $user): ?Business
    {
        $businesses = $this->viewableBusinesses($user);
        if ($businesses->isEmpty()) {
            return null;
        }

        $requestedId = (int) $request->query('business_id', 0);
        if ($requestedId > 0) {
            $match = $businesses->firstWhere('id', $requestedId);
            abort_unless($match !== null, 403);

            if ((int) $token->business_id !== (int) $match->id) {
                $token->forceFill(['business_id' => $match->id])->saveQuietly();
            }

            return $match;
        }

        return $businesses->firstWhere('id', $token->business_id) ?? $businesses->first();
    }

    private function viewableBusinesses(User $user)
    {
        return $user->activeMemberships()
            ->with(['business' => fn ($q) => $q->where('status', 'active')])
            ->get()
            ->map->business
            ->filter(fn (?Business $b) => $b !== null && $user->canInBusiness('orders.view', $b))
            ->values();
    }

    /** @return array<string, mixed> */
    private function serializeOrder(Order $order): array
    {
        $toCents = function (int $minor) use ($order): int {
            if ($order->currency === 'KHR') {
                $rate = max(1, (int) ($order->exchange_rate ?: 4100));

                return (int) round(($minor * 100) / $rate);
            }

            return $minor;
        };

        $source = match ($order->channel) {
            'telegram' => 'telegram',
            'qr' => 'tableQr',
            'pos' => 'staff',
            default => 'online',
        };

        $fulfillment = $order->fulfillment === 'dine_in' ? 'dineIn' : 'takeaway';

        $mapStatus = static fn (string $s): string => match ($s) {
            'new' => 'newOrder',
            'accepted', 'preparing', 'ready', 'served', 'completed', 'cancelled', 'rejected' => $s,
            default => 'newOrder',
        };

        $noteParts = array_filter([
            $order->delivery_address ? '📍 '.$order->delivery_address : null,
            $order->note ?: null,
        ]);

        return [
            'id' => 'kbi_'.$order->id,
            'kbi_order_id' => $order->id,
            'number' => (int) $order->number,
            'display_number' => $order->displayNumber(),
            'source' => $source,
            'channel' => $order->channel,
            'fulfillment' => $fulfillment,
            'kbi_fulfillment' => $order->fulfillment,
            'status' => $mapStatus($order->status->value),
            'kbi_status' => $order->status->value,
            'paymentStatus' => $order->payment_status === 'paid' ? 'paid' : 'unpaid',
            'idempotencyKey' => (string) ($order->idempotency_key ?: 'kbi-order-'.$order->id),
            'tableId' => $order->dining_table_id ? 'kbi_tb_'.$order->dining_table_id : null,
            'tableName' => $order->table?->name,
            'customerName' => (string) ($order->customer_name ?? ''),
            'customerPhone' => (string) ($order->customer_phone ?? ''),
            'deliveryAddress' => (string) ($order->delivery_address ?? ''),
            'note' => implode(' · ', $noteParts),
            'currency' => $order->currency,
            'totalMinor' => (int) $order->total_minor,
            'totalFormatted' => money($order->total_minor, $order->currency),
            'createdAt' => ($order->created_at ?? now())->copy()->utc()->toIso8601String(),
            'updatedAt' => ($order->updated_at ?? now())->copy()->utc()->toIso8601String(),
            'history' => $order->history->map(fn ($h) => [
                'status' => $mapStatus((string) $h->to_status),
                'at' => ($h->created_at ?? now())->copy()->utc()->toIso8601String(),
            ])->values()->all(),
            'lines' => $order->items->map(function ($item) use ($toCents): array {
                $variantSuffix = $item->variant_name ? ' ('.$item->variant_name.')' : '';

                return [
                    'itemId' => 'kbi_p_'.($item->product_id ?? $item->id),
                    'name' => [
                        'en' => (string) $item->name_en.$variantSuffix,
                        'km' => (string) ($item->name_km ?: $item->name_en).$variantSuffix,
                    ],
                    'basePriceCents' => $toCents((int) $item->base_price_minor),
                    'quantity' => (int) $item->quantity,
                    'note' => (string) ($item->note ?? ''),
                    'options' => $item->modifiers->map(fn ($m) => [
                        'groupId' => 'kbi_mg_'.$m->id,
                        'choiceId' => 'kbi_mo_'.($m->modifier_option_id ?? $m->id),
                        'groupName' => ['en' => (string) $m->group_name, 'km' => (string) $m->group_name],
                        'choiceName' => [
                            'en' => (string) $m->option_name_en,
                            'km' => (string) ($m->option_name_km ?: $m->option_name_en),
                        ],
                        'priceDeltaCents' => $toCents((int) $m->price_delta_minor),
                    ])->values()->all(),
                ];
            })->values()->all(),
        ];
    }
}
