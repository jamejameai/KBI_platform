<?php

namespace App\Services;

use App\Enums\OrderStatus;
use App\Events\OrderPlaced;
use App\Events\OrderStatusChanged;
use App\Models\Business;
use App\Models\Customer;
use App\Models\DiningTable;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\OrderItemModifier;
use App\Models\OrderStatusHistory;
use App\Models\ProductVariant;
use App\Models\StockLevel;
use App\Models\TelegramMiniApp;
use App\Models\User;
use App\Support\Money;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

/**
 * The single order engine for POS, QR-table and online orders.
 *
 * Prices, modifiers, availability and totals are always computed here from
 * the database — browser-submitted prices are ignored. Duplicate submissions
 * are collapsed with an idempotency key backed by a unique index.
 */
class OrderService
{
    public const CHANNELS = ['pos', 'qr', 'online', 'telegram'];

    public const FULFILLMENTS = ['dine_in', 'takeaway', 'pickup', 'delivery'];

    public function __construct(private InventoryService $inventory, private EntitlementService $entitlements) {}

    /**
     * @param  array{items: list<array>, fulfillment?: string, idempotency_key?: string, branch_id?: int,
     *   customer_id?: int, customer_name?: string, customer_phone?: string, delivery_address?: string,
     *   note?: string, discount_minor?: int}  $input
     */
    public function place(Business $b, array $input, string $channel, ?User $user = null, ?DiningTable $table = null,
        OrderStatus $initial = OrderStatus::New): Order
    {
        if (! in_array($channel, self::CHANNELS, true)) {
            throw new \InvalidArgumentException('Unknown channel');
        }
        $key = $input['idempotency_key'] ?? null;
        if ($key !== null && (! is_string($key) || ! preg_match('/^[A-Za-z0-9_-]{8,64}$/', $key))) {
            throw ValidationException::withMessages(['idempotency_key' => 'Invalid idempotency key.']);
        }
        if ($key && ($existing = $this->findByKey($b, $key))) {
            return $existing;
        }

        $fulfillment = $this->resolveFulfillment($b, $channel, $input, $table);
        $branchId = $this->resolveBranch($b, $channel, $input, $user, $table);
        $lines = $this->priceLines($b, $input['items'] ?? [], $channel);
        $this->assertStock($b, $lines, $branchId);

        $subtotal = array_sum(array_column($lines, 'line_total_minor'));
        $discount = 0;
        if (! empty($input['discount_minor'])) {
            if ($channel !== 'pos' || ! $user?->canInBusiness('discounts.apply', $b)) {
                throw ValidationException::withMessages(['discount' => __('You are not allowed to apply discounts.')]);
            }
            $discount = (int) $input['discount_minor'];
            if ($discount < 0 || $discount > $subtotal) {
                throw ValidationException::withMessages(['discount' => __('Discount cannot exceed the subtotal.')]);
            }
        }
        $taxable = $subtotal - $discount;
        $taxBp = (int) $b->tax_rate_bp;
        if ($taxBp > 0 && $b->tax_inclusive) {
            $total = $taxable;
            $tax = $total - Money::divRound($total * 10000, 10000 + $taxBp);
        } else {
            $tax = Money::percentOf($taxable, $taxBp);
            $total = $taxable + $tax;
        }
        $cost = array_sum(array_map(fn ($l) => $l['unit_cost_minor'] * $l['quantity'], $lines));
        $customerId = $this->resolveCustomer($b, $channel, $input);

        try {
            return DB::transaction(function () use ($b, $input, $channel, $user, $table, $initial, $key, $fulfillment,
                $branchId, $lines, $subtotal, $discount, $tax, $total, $cost, $customerId) {
                $number = (int) Business::query()->whereKey($b->id)->lockForUpdate()->value('next_order_number');
                Business::query()->whereKey($b->id)->update(['next_order_number' => $number + 1]);

                $order = new Order([
                    'branch_id' => $branchId,
                    'number' => $number,
                    'channel' => $channel,
                    'fulfillment' => $fulfillment,
                    'status' => $initial,
                    'payment_status' => 'unpaid',
                    'dining_table_id' => $table?->id,
                    'customer_id' => $customerId,
                    'customer_name' => isset($input['customer_name']) ? Str::limit(trim($input['customer_name']), 120, '') : null,
                    'customer_phone' => isset($input['customer_phone']) ? Str::limit(trim($input['customer_phone']), 32, '') : null,
                    'delivery_address' => $fulfillment === 'delivery' ? Str::limit(trim($input['delivery_address'] ?? ''), 250, '') : null,
                    'note' => isset($input['note']) ? Str::limit(trim($input['note']), 500, '') : null,
                    'currency' => $b->base_currency,
                    'subtotal_minor' => $subtotal,
                    'discount_minor' => $discount,
                    'tax_minor' => $tax,
                    'total_minor' => $total,
                    'cost_total_minor' => $cost,
                    'exchange_rate' => $b->currentRate(),
                    'idempotency_key' => $key,
                    'tracking_token' => Str::random(32),
                    'placed_by' => $user?->id,
                ]);
                $order->business_id = $b->id;
                if ($initial === OrderStatus::Completed) {
                    $order->accepted_at = now();
                    $order->completed_at = now();
                }
                $order->save();

                foreach ($lines as $l) {
                    $item = new OrderItem(collect($l)->except('modifiers')->all());
                    $item->business_id = $b->id;
                    $item->order_id = $order->id;
                    $item->save();
                    foreach ($l['modifiers'] as $mod) {
                        OrderItemModifier::create($mod + ['order_item_id' => $item->id]);
                    }
                }

                OrderStatusHistory::create(['order_id' => $order->id, 'from_status' => null,
                    'to_status' => $initial->value, 'user_id' => $user?->id]);

                if ($initial === OrderStatus::Completed) {
                    $order->setRelation('business', $b);
                    $this->inventory->deductForOrder($order);
                    $order->save();
                }

                OrderPlaced::dispatch($order);

                return $order;
            });
        } catch (UniqueConstraintViolationException $e) {
            if ($key && ($existing = $this->findByKey($b, $key))) {
                return $existing;
            }
            throw $e;
        }
    }

    public function transition(Order $order, OrderStatus $to, ?User $user, ?string $note = null): Order
    {
        return DB::transaction(function () use ($order, $to, $user, $note) {
            $order = Order::withoutGlobalScopes()->whereKey($order->id)->lockForUpdate()->firstOrFail();
            $from = $order->status;
            if (! $from->canTransitionTo($to)) {
                throw ValidationException::withMessages(['status' => __('An order cannot move from :from to :to.',
                    ['from' => $from->label(), 'to' => $to->label()])]);
            }
            $b = $order->business;
            $order->status = $to;
            match ($to) {
                OrderStatus::Accepted => $order->accepted_at = now(),
                OrderStatus::Completed => $order->completed_at = now(),
                OrderStatus::Cancelled, OrderStatus::Rejected => [$order->cancelled_at = now(),
                    $order->cancel_reason = $note ? Str::limit($note, 250, '') : null],
                default => null,
            };
            if (($to === OrderStatus::Accepted && $b->stock_deduction === 'on_accept') || $to === OrderStatus::Completed) {
                $this->inventory->deductForOrder($order);
            }
            if (in_array($to, [OrderStatus::Cancelled, OrderStatus::Rejected], true)) {
                if ($order->paid_minor > 0) {
                    throw ValidationException::withMessages(['status' => __('This order has payments. Refund it instead of cancelling.')]);
                }
                $this->inventory->reverseForOrder($order);
            }
            $order->save();
            OrderStatusHistory::create(['order_id' => $order->id, 'from_status' => $from->value,
                'to_status' => $to->value, 'user_id' => $user?->id, 'note' => $note ? Str::limit($note, 250, '') : null]);
            OrderStatusChanged::dispatch($order, $from->value);

            return $order;
        });
    }

    public function findByKey(Business $b, string $key): ?Order
    {
        return Order::withoutGlobalScopes()->where('business_id', $b->id)->where('idempotency_key', $key)->first();
    }

    /** Validate and price every line from database values. */
    public function priceLines(Business $b, array $items, string $channel): array
    {
        if (! is_array($items) || count($items) === 0) {
            throw ValidationException::withMessages(['items' => __('Your cart is empty.')]);
        }
        if (count($items) > 100) {
            throw ValidationException::withMessages(['items' => __('Too many items in one order.')]);
        }
        $public = $channel !== 'pos';
        $miniApp = $channel === 'telegram' ? $b->telegramMiniApp()->withoutGlobalScopes()->first() : null;
        $requireMenuFlag = $channel === 'telegram'
            ? ! ($miniApp ? $miniApp->includesAllProducts($b) : (! $b->hasCapability('menu') || TelegramMiniApp::isFoodOrCafe($b)))
            : $public;
        $lines = [];
        foreach (array_values($items) as $i => $item) {
            $qty = filter_var($item['quantity'] ?? null, FILTER_VALIDATE_INT);
            if ($qty === false || $qty < 1 || $qty > 999) {
                throw ValidationException::withMessages(["items.$i.quantity" => __('Invalid quantity.')]);
            }
            $note = isset($item['note']) && is_string($item['note']) ? Str::limit(trim($item['note']), 200, '') : null;

            if (! $public && isset($item['custom_name'])) {
                $price = filter_var($item['unit_price_minor'] ?? null, FILTER_VALIDATE_INT);
                if ($price === false || $price <= 0 || trim((string) $item['custom_name']) === '') {
                    throw ValidationException::withMessages(["items.$i" => __('Custom items need a name and a price.')]);
                }
                $lines[] = ['product_id' => null, 'product_variant_id' => null,
                    'name_en' => Str::limit(trim($item['custom_name']), 120, ''), 'name_km' => null, 'variant_name' => null,
                    'quantity' => $qty, 'base_price_minor' => $price, 'unit_price_minor' => $price, 'unit_cost_minor' => 0,
                    'line_total_minor' => $price * $qty, 'track_stock' => false, 'note' => $note, 'modifiers' => []];

                continue;
            }

            $variant = ProductVariant::withoutGlobalScopes()->where('business_id', $b->id)
                ->with(['product' => fn ($q) => $q->withoutGlobalScopes()->with(['modifierGroups' => fn ($q) => $q->withoutGlobalScopes()->with(['options' => fn ($q) => $q->withoutGlobalScopes()])])])
                ->find($item['variant_id'] ?? 0);
            $product = $variant?->product;
            if (! $variant || ! $variant->is_active || ! $product || $product->archived_at || (int) $product->business_id !== $b->id) {
                throw ValidationException::withMessages(["items.$i" => __('An item in your cart is no longer available.')]);
            }
            if (! $product->is_available || ($requireMenuFlag && ! $product->show_on_menu)) {
                throw ValidationException::withMessages(["items.$i" => __(':item is currently unavailable.', ['item' => loc($product)])]);
            }

            $chosen = array_values(array_unique(array_map('intval', (array) ($item['modifiers'] ?? []))));
            $groups = $product->modifierGroups;
            $allOptions = $groups->flatMap->options->keyBy('id');
            $mods = [];
            $delta = 0;
            foreach ($chosen as $optionId) {
                $opt = $allOptions->get($optionId);
                if (! $opt || ! $opt->is_available) {
                    throw ValidationException::withMessages(["items.$i.modifiers" => __('A selected option is not available.')]);
                }
            }
            foreach ($groups as $g) {
                $picked = $g->options->whereIn('id', $chosen);
                if ($picked->count() < $g->min_select || $picked->count() > max($g->max_select, $g->min_select)) {
                    throw ValidationException::withMessages(["items.$i.modifiers" => __('Choose :min–:max for :group.',
                        ['min' => $g->min_select, 'max' => $g->max_select, 'group' => loc($g)])]);
                }
                foreach ($picked as $opt) {
                    $delta += $opt->price_delta_minor;
                    $mods[] = ['modifier_option_id' => $opt->id, 'group_name' => loc($g), 'option_name_en' => $opt->name_en,
                        'option_name_km' => $opt->name_km, 'price_delta_minor' => $opt->price_delta_minor];
                }
            }
            $unit = $variant->price_minor + $delta;
            if ($unit < 0) {
                throw ValidationException::withMessages(["items.$i" => __('Invalid price configuration.')]);
            }
            $lines[] = [
                'product_id' => $product->id,
                'product_variant_id' => $variant->id,
                'name_en' => $product->name_en,
                'name_km' => $product->name_km,
                'variant_name' => $variant->is_default ? null : $variant->name_en,
                'quantity' => $qty,
                'base_price_minor' => $variant->price_minor,
                'unit_price_minor' => $unit,
                'unit_cost_minor' => $variant->cost_minor,
                'line_total_minor' => $unit * $qty,
                'track_stock' => $product->track_stock && $product->type === 'goods',
                'note' => $note,
                'modifiers' => $mods,
            ];
        }

        return $lines;
    }

    private function assertStock(Business $b, array $lines, ?int $branchId): void
    {
        if ($b->allow_negative_stock || ! $branchId) {
            return;
        }
        $need = [];
        foreach ($lines as $l) {
            if ($l['track_stock'] && $l['product_variant_id']) {
                $need[$l['product_variant_id']] = ($need[$l['product_variant_id']] ?? 0) + $l['quantity'];
            }
        }
        foreach ($need as $variantId => $qty) {
            $have = (int) StockLevel::withoutGlobalScopes()->where('branch_id', $branchId)->where('product_variant_id', $variantId)->value('quantity');
            if ($have < $qty) {
                $name = collect($lines)->firstWhere('product_variant_id', $variantId)['name_en'];
                throw ValidationException::withMessages(['items' => $have > 0
                    ? __('Only :n of :item left.', ['n' => $have, 'item' => $name])
                    : __(':item is sold out.', ['item' => $name])]);
            }
        }
    }

    private function resolveFulfillment(Business $b, string $channel, array $input, ?DiningTable $table): string
    {
        $f = $input['fulfillment'] ?? null;
        if ($channel === 'pos') {
            return in_array($f, self::FULFILLMENTS, true) ? $f : 'takeaway';
        }
        if ($channel === 'telegram') {
            $miniApp = $b->telegramMiniApp()->withoutGlobalScopes()->first();
            if (! $b->isActive() || ! $miniApp || ! $miniApp->is_enabled || ! $this->entitlements->allows($b, 'telegram_mini_app')) {
                throw ValidationException::withMessages(['menu' => __('This Telegram Mini App is not accepting orders right now.')]);
            }
            $allowed = $miniApp->enabledFulfillments();
            if (! in_array($f, $allowed, true)) {
                throw ValidationException::withMessages(['fulfillment' => __('Choose how you want to receive your order.')]);
            }
            if (trim($input['customer_name'] ?? '') === '' || ! preg_match('/^[0-9+\s-]{6,20}$/', Money::khmerDigitsToLatin($input['customer_phone'] ?? ''))) {
                throw ValidationException::withMessages(['customer_phone' => __('Please enter your name and a valid phone number.')]);
            }
            if ($f === 'delivery' && trim($input['delivery_address'] ?? '') === '') {
                throw ValidationException::withMessages(['delivery_address' => __('Please enter a delivery address.')]);
            }

            return $f;
        }
        if (! $b->isActive() || ! $b->menu_published) {
            throw ValidationException::withMessages(['menu' => __('This shop is not accepting orders right now.')]);
        }
        if ($channel === 'qr') {
            if (! $b->qr_ordering_enabled || ! $this->entitlements->allows($b, 'digital_menu')) {
                throw ValidationException::withMessages(['menu' => __('Ordering from the menu is turned off.')]);
            }
            if ($table) {
                if ((int) $table->business_id !== $b->id || ! $table->is_active) {
                    throw ValidationException::withMessages(['table' => __('This table QR code is no longer valid.')]);
                }

                return 'dine_in';
            }
            if (! $b->takeaway_enabled) {
                throw ValidationException::withMessages(['fulfillment' => __('Please scan the QR code on your table to order.')]);
            }

            return 'takeaway';
        }
        // online storefront
        if (! $b->online_ordering_enabled || ! $this->entitlements->allows($b, 'online_store')) {
            throw ValidationException::withMessages(['menu' => __('Online ordering is turned off.')]);
        }
        $allowed = array_keys(array_filter(['pickup' => $b->pickup_enabled, 'delivery' => $b->delivery_enabled, 'takeaway' => $b->takeaway_enabled]));
        if (! in_array($f, $allowed, true)) {
            throw ValidationException::withMessages(['fulfillment' => __('Choose how you want to receive your order.')]);
        }
        if (trim($input['customer_name'] ?? '') === '' || ! preg_match('/^[0-9+\s-]{6,20}$/', Money::khmerDigitsToLatin($input['customer_phone'] ?? ''))) {
            throw ValidationException::withMessages(['customer_phone' => __('Please enter your name and a valid phone number.')]);
        }
        if ($f === 'delivery' && trim($input['delivery_address'] ?? '') === '') {
            throw ValidationException::withMessages(['delivery_address' => __('Please enter a delivery address.')]);
        }

        return $f;
    }

    private function resolveBranch(Business $b, string $channel, array $input, ?User $user, ?DiningTable $table): ?int
    {
        if ($channel === 'pos' && ! empty($input['branch_id'])) {
            $id = $b->branches()->where('is_active', true)->whereKey($input['branch_id'])->value('id');
            if (! $id) {
                throw ValidationException::withMessages(['branch_id' => __('Unknown branch.')]);
            }
            if ($user && ! $user->membershipFor($b)?->canAccessBranch($id)) {
                throw ValidationException::withMessages(['branch_id' => __('You are not assigned to this branch.')]);
            }

            return $id;
        }
        if ($table?->branch_id) {
            return $table->branch_id;
        }

        return $b->branches()->where('is_main', true)->value('id') ?? $b->branches()->value('id');
    }

    private function resolveCustomer(Business $b, string $channel, array $input): ?int
    {
        if (! empty($input['customer_id'])) {
            return $b->customers()->whereKey($input['customer_id'])->value('id')
                ?? throw ValidationException::withMessages(['customer_id' => __('Unknown customer.')]);
        }
        if (in_array($channel, ['online', 'telegram'], true) && ! empty($input['customer_phone'])) {
            $phone = Money::khmerDigitsToLatin(trim($input['customer_phone']));
            $c = Customer::withoutGlobalScopes()->where('business_id', $b->id)->where('phone', $phone)->first();
            if (! $c) {
                $c = new Customer(['name' => Str::limit(trim($input['customer_name']), 120, ''), 'phone' => $phone]);
                $c->business_id = $b->id;
                $c->save();
            }

            return $c->id;
        }

        return null;
    }
}
