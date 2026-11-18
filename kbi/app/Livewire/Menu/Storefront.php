<?php

namespace App\Livewire\Menu;

use App\Models\Business;
use App\Models\DiningTable;
use App\Models\Product;
use App\Models\ProductCategory;
use App\Services\EntitlementService;
use App\Services\OrderService;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Validation\ValidationException;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Locked;
use Livewire\Component;

/**
 * Public menu (/m/{slug}), table menu (/m/{slug}/table/{token}) and online
 * store (/store/{slug}). Prices shown here are for display only — the order
 * engine re-prices every line from the database.
 */
#[Layout('components.layouts.menu')]
class Storefront extends Component
{
    #[Locked]
    public int $businessId;

    #[Locked]
    public ?int $tableId = null;

    #[Locked]
    public string $mode = 'menu'; // menu | table | online

    #[Locked]
    public bool $preview = false;

    public function mount(Business $business, ?string $token = null): void
    {
        abort_if($business->status !== 'active', 404);
        $this->businessId = $business->id;
        $route = request()->route()?->getName();
        $this->mode = match ($route) {
            'menu.table' => 'table', 'store.show' => 'online', default => 'menu'
        };
        if ($this->mode === 'table') {
            $table = DiningTable::withoutGlobalScopes()->where('business_id', $business->id)->where('qr_token', $token)->where('is_active', true)->whereNull('deleted_at')->first();
            if (! $table) {
                abort(response()->view('menu.invalid-table', ['business' => $business], 404));
            }
            $this->tableId = $table->id;
        }
        // Owners and staff can preview an unpublished menu; customers cannot.
        $this->preview = ! $business->menu_published && (bool) auth()->user()?->membershipFor($business);
        if (! $business->menu_published && ! $this->preview) {
            abort(response()->view('menu.unavailable', ['business' => $business], 404));
        }
        if (! session()->has('locale')) {
            app()->setLocale($business->default_locale ?: 'km');
        }
    }

    private function business(): Business
    {
        return Business::query()->with('type')->findOrFail($this->businessId);
    }

    public function placeOrder(array $items, array $details, string $key, OrderService $orders)
    {
        $b = $this->business();
        abort_if($b->status !== 'active', 404);
        $limitKey = 'menu-order:'.request()->ip();
        if (RateLimiter::tooManyAttempts($limitKey, config('kbi.public_order_rate_per_minute'))) {
            return ['error' => __('Too many orders from this device. Please wait a minute.')];
        }
        $table = $this->tableId ? DiningTable::withoutGlobalScopes()->where('business_id', $b->id)->where('is_active', true)->find($this->tableId) : null;
        if ($this->mode === 'table' && ! $table) {
            return ['error' => __('This table QR code is no longer valid.')];
        }

        // Only whitelisted fields reach the engine; prices from the browser are dropped.
        $clean = array_map(fn ($i) => [
            'variant_id' => (int) ($i['variant_id'] ?? 0),
            'quantity' => (int) ($i['quantity'] ?? 0),
            'modifiers' => array_map('intval', array_slice((array) ($i['modifiers'] ?? []), 0, 30)),
            'note' => is_string($i['note'] ?? null) ? $i['note'] : null,
        ], array_slice($items, 0, 100));
        $input = [
            'items' => $clean,
            'idempotency_key' => $key,
            'fulfillment' => $details['fulfillment'] ?? null,
            'customer_name' => is_string($details['name'] ?? null) ? $details['name'] : null,
            'customer_phone' => is_string($details['phone'] ?? null) ? $details['phone'] : null,
            'delivery_address' => is_string($details['address'] ?? null) ? $details['address'] : null,
            'note' => is_string($details['note'] ?? null) ? $details['note'] : null,
        ];

        RateLimiter::hit($limitKey, 60);
        try {
            $order = $orders->place($b, $input, $this->mode === 'online' ? 'online' : 'qr', null, $table);
        } catch (ValidationException $e) {
            // Returned to the cart sheet so the customer sees exactly what to fix.
            return ['error' => collect($e->errors())->flatten()->first()];
        }
        $this->redirectRoute('order.track', ['token' => $order->tracking_token]);

        return ['ok' => true];
    }

    public function render(EntitlementService $ent)
    {
        $b = $this->business();
        $categories = ProductCategory::withoutGlobalScopes()->where('business_id', $b->id)->where('show_on_menu', true)->whereNull('deleted_at')->orderBy('sort')->get();
        $products = Product::withoutGlobalScopes()->where('business_id', $b->id)->whereNull('archived_at')->where('show_on_menu', true)
            ->with(['variants' => fn ($q) => $q->withoutGlobalScopes()->where('is_active', true)->orderBy('sort'),
                'modifierGroups' => fn ($q) => $q->withoutGlobalScopes()->with(['options' => fn ($q) => $q->withoutGlobalScopes()->orderBy('sort')])])
            ->orderBy('sort')->orderBy('name_en')->get();
        $km = app()->getLocale() === 'km';
        $pick = fn ($m, $f = 'name') => $km ? ($m->{$f.'_km'} ?: $m->{$f.'_en'}) : ($m->{$f.'_en'} ?: $m->{$f.'_km'});

        $menu = $products->filter(fn ($p) => $p->variants->isNotEmpty())->map(fn ($p) => [
            'id' => $p->id,
            'category' => $categories->contains('id', $p->product_category_id) ? $p->product_category_id : 0,
            'name' => $pick($p), 'alt' => $km ? $p->name_en : $p->name_km,
            'description' => $pick($p, 'description'),
            'image' => $p->imageUrl(),
            'available' => $p->is_available,
            'variants' => $p->variants->map(fn ($v) => ['id' => $v->id, 'name' => $v->is_default && $p->variants->count() === 1 ? '' : $pick($v), 'price' => $v->price_minor])->values(),
            'groups' => $p->modifierGroups->map(fn ($g) => ['id' => $g->id, 'name' => $pick($g), 'min' => $g->min_select, 'max' => max($g->max_select, $g->min_select),
                'options' => $g->options->map(fn ($o) => ['id' => $o->id, 'name' => $pick($o), 'delta' => $o->price_delta_minor, 'default' => $o->is_default, 'available' => $o->is_available])->values()])->values(),
        ])->values();

        $cats = $categories->filter(fn ($c) => $menu->contains('category', $c->id))->map(fn ($c) => ['id' => $c->id, 'name' => $pick($c)])->values();
        if ($menu->contains('category', 0)) {
            $cats->push(['id' => 0, 'name' => __('Other')]);
        }
        $table = $this->tableId ? DiningTable::withoutGlobalScopes()->find($this->tableId) : null;
        $canOrder = match ($this->mode) {
            'table' => $b->qr_ordering_enabled && $ent->allows($b, 'digital_menu'),
            'menu' => $b->qr_ordering_enabled && $b->takeaway_enabled && $ent->allows($b, 'digital_menu'),
            'online' => $b->online_ordering_enabled && $ent->allows($b, 'online_store'),
        };
        $fulfillments = $this->mode === 'online'
            ? array_keys(array_filter(['pickup' => $b->pickup_enabled, 'delivery' => $b->delivery_enabled, 'takeaway' => $b->takeaway_enabled])) : [];
        $cur = config("kbi.currencies.{$b->base_currency}");

        return view('livewire.menu.storefront', [
            'b' => $b, 'table' => $table, 'menu' => $menu, 'cats' => $cats, 'canOrder' => $canOrder && ($this->mode !== 'online' || $fulfillments),
            'fulfillments' => $fulfillments,
            'currency' => ['code' => $b->base_currency, 'decimals' => $cur['decimals'], 'symbol' => $cur['symbol'], 'after' => $cur['symbol_after']],
            'methods' => collect($b->enabledPaymentMethods())->map(fn ($m) => __(config("kbi.payment_methods.$m.label")))->all(),
            'cartKey' => 'kbi-cart:'.$b->id.':'.$this->mode.':'.($this->tableId ?? 0),
        ])->title($b->displayName().($table ? ' · '.__('Table :t', ['t' => $table->name]) : ''));
    }
}
