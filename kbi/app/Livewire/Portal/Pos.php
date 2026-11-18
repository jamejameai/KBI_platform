<?php

namespace App\Livewire\Portal;

use App\Enums\OrderStatus;
use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\CashSession;
use App\Models\Customer;
use App\Models\Order;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Services\DebtService;
use App\Services\OrderService;
use App\Services\PaymentService;
use App\Support\Money;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Locked;
use Livewire\Attributes\Title;
use Livewire\Component;

#[Layout('components.layouts.portal')]
#[Title('Point of sale')]
class Pos extends Component
{
    use InteractsWithBusiness;

    protected string $permission = 'pos.use';

    public string $search = '';

    public string $category = '';

    /** @var list<array{key:string, variant_id?:int, custom_name?:string, unit_price_minor?:int, quantity:int, modifiers:array, note:string}> */
    public array $cart = [];

    public ?int $branchId = null;

    public ?int $customerId = null;

    public string $customerSearch = '';

    public string $discount = '';

    public string $fulfillment = 'takeaway';

    // option sheet (drives the dialog; null/false = closed)
    public $pickProductId = null;

    public ?int $pickVariantId = null;

    public array $pickModifiers = [];

    // custom item
    public bool $showCustom = false;

    public string $customName = '';

    public string $customPrice = '';

    // checkout
    public bool $showCheckout = false;

    public string $method = 'cash';

    public string $tenderCurrency = 'USD';

    public string $tendered = '';

    public string $reference = '';

    public string $dueDate = '';

    #[Locked]
    public string $idempotencyKey = '';

    #[Locked]
    public ?int $lastOrderId = null;

    public function mount(): void
    {
        $this->idempotencyKey = Str::random(32);
        $branches = $this->branches();
        $this->branchId = $branches->firstWhere('is_main', true)?->id ?? $branches->first()?->id;
        $this->tenderCurrency = $this->currency();
    }

    private function branches()
    {
        $ids = $this->branchIds();

        return $this->business()->branches()->where('is_active', true)->when($ids, fn ($q) => $q->whereIn('id', $ids))->get();
    }

    /** Barcode scanners type the code + Enter: an exact barcode/SKU match goes straight into the cart. */
    public function updatedSearch(): void
    {
        $code = trim($this->search);
        if ($code === '') {
            return;
        }
        $v = ProductVariant::query()->where('is_active', true)
            ->where(fn ($q) => $q->where('barcode', $code)->orWhere('sku', $code))
            ->whereHas('product', fn ($q) => $q->whereNull('archived_at')->where('is_available', true)->doesntHave('modifierGroups'))
            ->first();
        if ($v) {
            $this->addLine($v->id, []);
            $this->search = '';
        }
    }

    public function tapProduct(int $productId): void
    {
        $p = Product::query()->whereNull('archived_at')->with(['variants' => fn ($q) => $q->where('is_active', true), 'modifierGroups.options'])->findOrFail($productId);
        if ($p->variants->count() > 1 || $p->modifierGroups->isNotEmpty()) {
            $this->pickProductId = $p->id;
            $this->pickVariantId = $p->variants->first()?->id;
            $this->pickModifiers = $p->modifierGroups->flatMap(fn ($g) => $g->options->where('is_default', true)->pluck('id'))->map(fn ($id) => (string) $id)->values()->all();

            return;
        }
        $this->addLine($p->variants->first()->id, []);
    }

    public function confirmPick(): void
    {
        if ($this->pickVariantId) {
            $this->addLine($this->pickVariantId, array_map('intval', $this->pickModifiers));
        }
        $this->reset('pickProductId', 'pickVariantId', 'pickModifiers');
    }

    private function addLine(int $variantId, array $mods): void
    {
        sort($mods);
        $key = $variantId.':'.implode(',', $mods);
        foreach ($this->cart as $i => $l) {
            if ($l['key'] === $key) {
                $this->cart[$i]['quantity'] = min(999, $l['quantity'] + 1);

                return;
            }
        }
        $this->cart[] = ['key' => $key, 'variant_id' => $variantId, 'quantity' => 1, 'modifiers' => $mods, 'note' => ''];
    }

    public function addCustom(): void
    {
        $this->validate(['customName' => ['required', 'string', 'max:120'], 'customPrice' => ['required']]);
        try {
            $price = Money::parse($this->customPrice, $this->currency());
        } catch (\InvalidArgumentException) {
            throw ValidationException::withMessages(['customPrice' => __('Enter a valid price.')]);
        }
        $this->cart[] = ['key' => 'c'.Str::random(6), 'custom_name' => $this->customName, 'unit_price_minor' => $price, 'quantity' => 1, 'modifiers' => [], 'note' => ''];
        $this->reset('showCustom', 'customName', 'customPrice');
    }

    public function inc(int $i): void
    {
        if (isset($this->cart[$i])) {
            $this->cart[$i]['quantity'] = min(999, $this->cart[$i]['quantity'] + 1);
        }
    }

    public function dec(int $i): void
    {
        if (! isset($this->cart[$i])) {
            return;
        }
        if (--$this->cart[$i]['quantity'] < 1) {
            unset($this->cart[$i]);
            $this->cart = array_values($this->cart);
        }
    }

    public function clear(): void
    {
        $this->reset('cart', 'customerId', 'discount', 'lastOrderId');
    }

    private function discountMinor(): int
    {
        if (trim($this->discount) === '' || ! $this->can('discounts.apply')) {
            return 0;
        }
        try {
            return max(0, Money::parse($this->discount, $this->currency()));
        } catch (\InvalidArgumentException) {
            return 0;
        }
    }

    private function preview(OrderService $orders): array
    {
        if (! $this->cart) {
            return ['lines' => [], 'subtotal' => 0, 'error' => null];
        }
        try {
            $lines = $orders->priceLines($this->business(), $this->cart, 'pos');

            return ['lines' => $lines, 'subtotal' => array_sum(array_column($lines, 'line_total_minor')), 'error' => null];
        } catch (ValidationException $e) {
            return ['lines' => [], 'subtotal' => 0, 'error' => collect($e->errors())->flatten()->first()];
        }
    }

    public function openCheckout(OrderService $orders): void
    {
        $this->authorizeTo('pos.use');
        $p = $this->preview($orders);
        if ($p['error'] || ! $p['lines']) {
            $this->toast($p['error'] ?? __('Your cart is empty.'), 'error');

            return;
        }
        $total = max(0, $p['subtotal'] - $this->discountMinor());
        $this->tenderCurrency = $this->currency();
        $this->tendered = Money::toDecimalString($total, $this->currency());
        $this->showCheckout = true;
    }

    public function checkout(OrderService $orders, PaymentService $payments, DebtService $debts): void
    {
        $this->authorizeTo('pos.use');
        $b = $this->business();
        $methods = array_merge(array_unique(array_merge(['cash'], $b->enabledPaymentMethods())), ['credit']);
        $this->validate([
            'method' => ['required', 'in:'.implode(',', $methods)],
            'tenderCurrency' => ['required', 'in:USD,KHR'],
            'fulfillment' => ['required', 'in:'.implode(',', OrderService::FULFILLMENTS)],
            'reference' => ['nullable', 'string', 'max:120'],
            'dueDate' => ['nullable', 'date'],
        ]);
        if ($this->method === 'credit') {
            $this->authorizeTo('debts.manage');
            if (! $this->customerId) {
                throw ValidationException::withMessages(['customerId' => __('Choose a customer to sell on credit.')]);
            }
        }
        $tendered = 0;
        if ($this->method !== 'credit') {
            try {
                $tendered = Money::parse($this->tendered, $this->tenderCurrency);
            } catch (\InvalidArgumentException) {
                throw ValidationException::withMessages(['tendered' => __('Enter a valid amount.')]);
            }
        }

        $order = DB::transaction(function () use ($orders, $payments, $debts, $b, $tendered) {
            $order = $orders->place($b, [
                'items' => $this->cart, 'branch_id' => $this->branchId, 'customer_id' => $this->customerId,
                'discount_minor' => $this->discountMinor(), 'fulfillment' => $this->fulfillment,
                'idempotency_key' => $this->idempotencyKey,
            ], 'pos', auth()->user(), null, OrderStatus::Completed);

            if ($order->wasRecentlyCreated) {
                if ($this->method === 'credit') {
                    $debts->createFromOrder($order, Customer::query()->findOrFail($this->customerId), $this->dueDate ?: null, auth()->user());
                } elseif ($tendered > 0) {
                    $payments->record($order, $this->method, $tendered, $this->tenderCurrency, auth()->user(), $this->reference ?: null);
                }
            }

            return $order;
        });

        $this->lastOrderId = $order->id;
        $this->reset('cart', 'customerId', 'discount', 'showCheckout', 'reference', 'dueDate', 'customerSearch');
        $this->method = 'cash';
        $this->idempotencyKey = Str::random(32);
        $this->toast(__('Sale :n saved.', ['n' => $order->displayNumber()]));
    }

    public function render(OrderService $orders)
    {
        $b = $this->business();
        $products = Product::query()->whereNull('archived_at')->where('is_available', true)
            ->with(['defaultVariant', 'variants' => fn ($q) => $q->where('is_active', true)])->withCount('modifierGroups')
            ->when($this->category !== '', fn ($q) => $q->where('product_category_id', (int) $this->category))
            ->when(trim($this->search) !== '', function ($q) {
                $s = trim($this->search);
                $like = '%'.str_replace(['%', '_'], ['\%', '\_'], $s).'%';
                $q->where(fn ($q) => $q->where('name_en', 'like', $like)->orWhere('name_km', 'like', $like)
                    ->orWhereHas('variants', fn ($q) => $q->where('barcode', $s)->orWhere('sku', $s)));
            })
            ->orderBy('sort')->orderBy('name_en')->limit(60)->get();

        $preview = $this->preview($orders);
        $discount = min($this->discountMinor(), $preview['subtotal']);
        $total = $preview['subtotal'] - $discount;
        $tax = 0;
        if ($b->tax_rate_bp > 0 && ! $b->tax_inclusive) {
            $tax = Money::percentOf($total, $b->tax_rate_bp);
            $total += $tax;
        }
        $rate = $b->currentRate();
        $tenderedBase = 0;
        try {
            $tenderedBase = $this->tendered !== '' ? Money::convert(Money::parse($this->tendered, $this->tenderCurrency), $this->tenderCurrency, $b->base_currency, $rate) : 0;
        } catch (\InvalidArgumentException) {
        }

        $pick = $this->pickProductId ? Product::query()->with(['variants' => fn ($q) => $q->where('is_active', true), 'modifierGroups.options' => fn ($q) => $q->where('is_available', true)])->find($this->pickProductId) : null;

        return view('livewire.portal.pos', [
            'products' => $products,
            'categories' => $b->categories()->orderBy('sort')->get(),
            'preview' => $preview,
            'discountMinor' => $discount,
            'tax' => $tax,
            'total' => $total,
            'totalKhr' => $b->base_currency === 'USD' ? Money::convert($total, 'USD', 'KHR', $rate) : $total,
            'change' => max(0, $tenderedBase - $total),
            'rate' => $rate,
            'branches' => $this->branches(),
            'customers' => Customer::query()->when(trim($this->customerSearch) !== '', fn ($q) => $q->where(fn ($q) => $q
                ->where('name', 'like', '%'.trim($this->customerSearch).'%')->orWhere('phone', 'like', '%'.trim($this->customerSearch).'%')))
                ->orderBy('name')->limit(8)->get(),
            'customer' => $this->customerId ? Customer::query()->find($this->customerId) : null,
            'methods' => array_unique(array_merge(['cash'], $b->enabledPaymentMethods())),
            'pick' => $pick,
            'cashOpen' => CashSession::query()->where('branch_id', $this->branchId)->whereNull('closed_at')->exists(),
            'lastOrder' => $this->lastOrderId ? Order::query()->find($this->lastOrderId) : null,
            'canDiscount' => $this->can('discounts.apply'),
            'canCredit' => $this->can('debts.manage'),
        ]);
    }
}
