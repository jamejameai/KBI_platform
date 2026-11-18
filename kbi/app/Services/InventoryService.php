<?php

namespace App\Services;

use App\Models\Branch;
use App\Models\Business;
use App\Models\InventoryMovement;
use App\Models\Order;
use App\Models\ProductVariant;
use App\Models\Purchase;
use App\Models\PurchaseItem;
use App\Models\StockLevel;
use App\Models\StockTransfer;
use App\Models\User;
use App\Support\Money;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * The only code path that changes stock. Every change writes an
 * append-only InventoryMovement with the resulting balance.
 */
class InventoryService
{
    public function __construct(private LedgerService $ledger, private AuditLogger $audit) {}

    /** Must run inside a DB transaction. */
    public function move(Business $b, int $branchId, ProductVariant $variant, int $qty, string $type,
        ?Model $reference = null, ?int $unitCostMinor = null, ?string $note = null, bool $enforce = true): InventoryMovement
    {
        if ((int) $variant->business_id !== $b->id) {
            throw new \LogicException('Variant does not belong to business.');
        }
        if (! Branch::withoutGlobalScopes()->where('business_id', $b->id)->whereKey($branchId)->exists()) {
            throw new \LogicException('Branch does not belong to business.');
        }
        if ($qty === 0) {
            throw ValidationException::withMessages(['quantity' => __('Quantity must not be zero.')]);
        }

        $level = $this->lockLevel($b, $branchId, $variant->id);
        $new = $level->quantity + $qty;
        if ($enforce && $qty < 0 && $new < 0 && ! $b->allow_negative_stock) {
            throw ValidationException::withMessages([
                'quantity' => __('Not enough stock for :item (available: :n).', ['item' => $variant->label(), 'n' => $level->quantity]),
            ]);
        }
        $level->quantity = $new;
        $level->save();

        $m = new InventoryMovement([
            'branch_id' => $branchId,
            'product_variant_id' => $variant->id,
            'type' => $type,
            'quantity' => $qty,
            'balance_after' => $new,
            'unit_cost_minor' => $unitCostMinor,
            'reference_type' => $reference ? class_basename($reference) : null,
            'reference_id' => $reference?->getKey(),
            'user_id' => auth()->id(),
            'note' => $note ? mb_substr($note, 0, 250) : null,
        ]);
        $m->business_id = $b->id;
        $m->save();

        return $m;
    }

    private function lockLevel(Business $b, int $branchId, int $variantId): StockLevel
    {
        $q = fn () => StockLevel::withoutGlobalScopes()->where('branch_id', $branchId)
            ->where('product_variant_id', $variantId)->lockForUpdate()->first();
        $level = $q();
        if (! $level) {
            $level = new StockLevel(['branch_id' => $branchId, 'product_variant_id' => $variantId, 'quantity' => 0]);
            $level->business_id = $b->id;
            try {
                $level->save();
            } catch (UniqueConstraintViolationException) {
                // created concurrently
            }
            $level = $q();
        }

        return $level;
    }

    public function available(ProductVariant $variant, int $branchId): int
    {
        return (int) StockLevel::withoutGlobalScopes()->where('branch_id', $branchId)
            ->where('product_variant_id', $variant->id)->value('quantity');
    }

    public function adjust(Business $b, int $branchId, ProductVariant $variant, int $newQuantity, string $reason): ?InventoryMovement
    {
        return DB::transaction(function () use ($b, $branchId, $variant, $newQuantity, $reason) {
            $current = $this->lockLevel($b, $branchId, $variant->id)->quantity;
            $delta = $newQuantity - $current;
            if ($delta === 0) {
                return null;
            }
            $m = $this->move($b, $branchId, $variant, $delta, 'adjustment', null, $variant->cost_minor, $reason, false);
            $this->audit->business('inventory.adjusted', $variant, ['branch_id' => $branchId, 'from' => $current, 'to' => $newQuantity, 'reason' => $reason], $b->id);

            return $m;
        });
    }

    /**
     * Receive stock from a supplier. Updates weighted-average cost and, when
     * paid, records a cash outflow. Purchases are inventory cost, not expenses —
     * cost reaches profit through COGS when the goods are sold.
     *
     * @param  array{branch_id:int, supplier_id?:int|null, reference?:string|null, currency:string, paid?:bool, note?:string|null, items: list<array{variant_id:int, quantity:int, unit_cost_minor:int}>}  $data
     */
    public function receivePurchase(Business $b, array $data, User $by): Purchase
    {
        if (empty($data['items'])) {
            throw ValidationException::withMessages(['items' => __('Add at least one item.')]);
        }

        return DB::transaction(function () use ($b, $data, $by) {
            $rate = $b->currentRate();
            $currency = $data['currency'];
            $total = 0;
            $rows = [];
            foreach ($data['items'] as $i => $item) {
                $variant = ProductVariant::withoutGlobalScopes()->where('business_id', $b->id)->find($item['variant_id']);
                if (! $variant || (int) $item['quantity'] <= 0 || (int) $item['unit_cost_minor'] < 0) {
                    throw ValidationException::withMessages(["items.$i" => __('Invalid purchase line.')]);
                }
                $line = (int) $item['quantity'] * (int) $item['unit_cost_minor'];
                $total += $line;
                $rows[] = [$variant, (int) $item['quantity'], (int) $item['unit_cost_minor'], $line];
            }
            $supplierId = isset($data['supplier_id']) && $data['supplier_id']
                ? $b->suppliers()->whereKey($data['supplier_id'])->value('id') : null;

            $p = new Purchase([
                'branch_id' => $data['branch_id'],
                'supplier_id' => $supplierId,
                'reference' => $data['reference'] ?? null,
                'status' => 'received',
                'currency' => $currency,
                'total_minor' => $total,
                'base_total_minor' => Money::convert($total, $currency, $b->base_currency, $rate),
                'exchange_rate' => $rate,
                'paid' => (bool) ($data['paid'] ?? true),
                'received_at' => now(),
                'user_id' => $by->id,
                'note' => $data['note'] ?? null,
            ]);
            $p->business_id = $b->id;
            $p->save();

            foreach ($rows as [$variant, $qty, $unit, $line]) {
                PurchaseItem::create(['purchase_id' => $p->id, 'product_variant_id' => $variant->id,
                    'quantity' => $qty, 'unit_cost_minor' => $unit, 'line_total_minor' => $line]);
                $unitBase = Money::convert($unit, $currency, $b->base_currency, $rate);
                $onHand = max(0, (int) StockLevel::withoutGlobalScopes()->where('product_variant_id', $variant->id)->sum('quantity'));
                $variant->cost_minor = $onHand + $qty > 0
                    ? Money::divRound($onHand * $variant->cost_minor + $qty * $unitBase, $onHand + $qty)
                    : $unitBase;
                $variant->save();
                $this->move($b, (int) $data['branch_id'], $variant, $qty, 'purchase', $p, $unitBase, $data['reference'] ?? null);
            }

            if ($p->paid && $p->base_total_minor > 0) {
                $this->ledger->record($b->id, 'out', 'purchase', $p->base_total_minor, $p, 'cash', (int) $data['branch_id']);
            }
            $this->audit->business('inventory.purchase_received', $p, ['total' => $p->base_total_minor], $b->id);

            return $p;
        });
    }

    public function transfer(Business $b, ProductVariant $variant, int $fromBranch, int $toBranch, int $qty, ?string $note, User $by): StockTransfer
    {
        if ($fromBranch === $toBranch || $qty <= 0) {
            throw ValidationException::withMessages(['quantity' => __('Choose two different branches and a positive quantity.')]);
        }

        return DB::transaction(function () use ($b, $variant, $fromBranch, $toBranch, $qty, $note, $by) {
            $t = new StockTransfer(['from_branch_id' => $fromBranch, 'to_branch_id' => $toBranch,
                'product_variant_id' => $variant->id, 'quantity' => $qty, 'user_id' => $by->id, 'note' => $note]);
            $t->business_id = $b->id;
            $t->save();
            $this->move($b, $fromBranch, $variant, -$qty, 'transfer_out', $t, $variant->cost_minor, $note);
            $this->move($b, $toBranch, $variant, $qty, 'transfer_in', $t, $variant->cost_minor, $note);
            $this->audit->business('inventory.transferred', $t, ['qty' => $qty], $b->id);

            return $t;
        });
    }

    /** Deduct stock for an order's tracked lines (inside the order transaction). */
    public function deductForOrder(Order $order): void
    {
        if ($order->stock_deducted_at) {
            return;
        }
        $b = $order->business;
        $branchId = $order->branch_id ?? $b->mainBranch?->id;
        foreach ($order->items()->with('variant.product')->get() as $item) {
            if ($item->track_stock && $item->variant) {
                // Availability was enforced at placement; never block fulfilment here.
                $this->move($b, $branchId, $item->variant, -$item->quantity, 'sale', $order, $item->unit_cost_minor, null, false);
            }
        }
        $order->stock_deducted_at = now();
    }

    public function reverseForOrder(Order $order, string $type = 'sale_reversal'): void
    {
        if (! $order->stock_deducted_at) {
            return;
        }
        $b = $order->business;
        $branchId = $order->branch_id ?? $b->mainBranch?->id;
        foreach ($order->items()->with('variant.product')->get() as $item) {
            if ($item->track_stock && $item->variant) {
                $this->move($b, $branchId, $item->variant, $item->quantity, $type, $order, $item->unit_cost_minor, null, false);
            }
        }
        $order->stock_deducted_at = null;
    }

    /** Variants at or below their low-stock threshold. */
    public function lowStock(Business $b, ?array $branchIds = null): Collection
    {
        return ProductVariant::withoutGlobalScopes()
            ->where('business_id', $b->id)->where('is_active', true)->whereNotNull('low_stock_threshold')
            ->whereHas('product', fn ($q) => $q->withoutGlobalScopes()->whereNull('archived_at')->where('track_stock', true))
            ->withSum(['stockLevels as stock' => fn ($q) => $q->withoutGlobalScopes()->when($branchIds, fn ($q) => $q->whereIn('branch_id', $branchIds))], 'quantity')
            ->with(['product' => fn ($q) => $q->withoutGlobalScopes()])
            ->get()
            ->filter(fn ($v) => (int) $v->stock <= $v->low_stock_threshold)
            ->sortBy(fn ($v) => (int) $v->stock)
            ->values();
    }
}
