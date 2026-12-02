<?php

namespace App\Livewire\Portal;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\InventoryMovement;
use App\Models\ProductVariant;
use App\Models\Purchase;
use App\Models\Supplier;
use App\Services\InventoryService;
use App\Support\Money;
use Illuminate\Validation\ValidationException;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;
use Livewire\WithPagination;

#[Layout('components.layouts.portal')]
#[Title('Inventory')]
class Inventory extends Component
{
    use InteractsWithBusiness, WithPagination;

    protected string $permission = 'inventory.view';

    #[Url]
    public string $tab = 'stock';

    #[Url(except: '')]
    public string $search = '';

    #[Url(except: 'all')]
    public string $statusFilter = 'all';

    public ?int $branchId = null;

    // adjust
    public $adjustVariant = null;

    public string $adjustQty = '';

    public string $adjustReason = '';

    // receive
    public array $purchase = ['supplier_id' => '', 'reference' => '', 'currency' => 'USD', 'paid' => true, 'note' => ''];

    public array $lines = [];

    // transfer
    public array $transfer = ['variant_id' => '', 'from' => '', 'to' => '', 'quantity' => '', 'note' => ''];

    // suppliers
    public bool $showSupplier = false;

    public ?int $supplierId = null;

    public array $supplier = ['name' => '', 'contact_person' => '', 'phone' => '', 'address' => '', 'note' => ''];

    public function mount(): void
    {
        $this->branchId = $this->branches()->firstWhere('is_main', true)?->id ?? $this->branches()->first()?->id;
        $this->purchase['currency'] = $this->currency();
        $this->lines = [['variant_id' => '', 'quantity' => '', 'unit_cost' => '']];
    }

    private function branches()
    {
        $ids = $this->branchIds();

        return $this->business()->branches()->where('is_active', true)->when($ids, fn ($q) => $q->whereIn('id', $ids))->get();
    }

    private function assertBranch(?int $id): int
    {
        abort_unless($id && $this->branches()->contains('id', $id), 403);

        return $id;
    }

    public function updatingSearch(): void
    {
        $this->resetPage();
    }

    public function updatingStatusFilter(): void
    {
        $this->resetPage();
    }

    public function toggleLowStockFilter(): void
    {
        $this->tab = 'stock';
        $this->statusFilter = $this->statusFilter === 'low' ? 'all' : 'low';
        $this->resetPage();
    }

    public function exportCsv()
    {
        $b = $this->business();
        $cur = $b->base_currency;
        $branchId = $this->assertBranch($this->branchId);
        $variants = ProductVariant::query()->where('is_active', true)
            ->whereHas('product', fn ($q) => $q->whereNull('archived_at')->where('track_stock', true)->where('type', 'goods'))
            ->with('product')
            ->withSum(['stockLevels as stock' => fn ($q) => $q->where('branch_id', $branchId)], 'quantity')
            ->orderBy('product_id')
            ->get();

        $filename = 'inventory-'.$b->slug.'-'.now()->format('Ymd').'.csv';

        return response()->streamDownload(function () use ($variants, $cur) {
            $out = fopen('php://output', 'w');
            fwrite($out, "\xEF\xBB\xBF");
            fputcsv($out, ['Product', 'SKU', 'In Stock', 'Alert At', 'Unit Cost', 'Total Value', 'Status']);
            foreach ($variants as $v) {
                $qty = (int) $v->stock;
                $alert = $v->low_stock_threshold;
                $status = $qty <= 0 ? 'Out of Stock' : ($alert !== null && $qty <= $alert ? 'Low Stock' : 'In Stock');
                fputcsv($out, [
                    $v->label(),
                    $v->sku ?: '',
                    $qty,
                    $alert ?? '',
                    Money::toDecimalString($v->cost_minor, $cur),
                    Money::toDecimalString(max(0, $qty) * $v->cost_minor, $cur),
                    $status,
                ]);
            }
            fclose($out);
        }, $filename, ['Content-Type' => 'text/csv; charset=UTF-8']);
    }

    public function startAdjust(int $variantId): void
    {
        $this->authorizeTo('inventory.manage');
        $v = ProductVariant::query()->findOrFail($variantId);
        $this->adjustVariant = $v->id;
        $this->adjustQty = (string) $v->stockAt($this->branchId);
        $this->adjustReason = '';
    }

    public function saveAdjust(InventoryService $inv): void
    {
        $this->authorizeTo('inventory.manage');
        $this->validate(['adjustQty' => ['required', 'integer', 'min:-1000000', 'max:1000000'], 'adjustReason' => ['required', 'string', 'max:200']]);
        $v = ProductVariant::query()->findOrFail((int) $this->adjustVariant);
        $inv->adjust($this->business(), $this->assertBranch($this->branchId), $v, (int) $this->adjustQty, $this->adjustReason);
        $this->adjustVariant = null;
        $this->toast(__('Stock updated.'));
    }

    public function addLine(): void
    {
        $this->lines[] = ['variant_id' => '', 'quantity' => '', 'unit_cost' => ''];
    }

    public function removeLine(int $i): void
    {
        unset($this->lines[$i]);
        $this->lines = array_values($this->lines) ?: [['variant_id' => '', 'quantity' => '', 'unit_cost' => '']];
    }

    public function receive(InventoryService $inv): void
    {
        $this->authorizeTo('inventory.manage');
        $this->validate([
            'purchase.currency' => ['required', 'in:USD,KHR'], 'purchase.reference' => ['nullable', 'string', 'max:64'],
            'purchase.supplier_id' => ['nullable', 'integer'], 'purchase.note' => ['nullable', 'string', 'max:500'],
            'lines' => ['required', 'array', 'min:1'], 'lines.*.variant_id' => ['required', 'integer'],
            'lines.*.quantity' => ['required', 'integer', 'min:1', 'max:1000000'], 'lines.*.unit_cost' => ['required'],
        ], [], ['lines.*.variant_id' => __('product'), 'lines.*.quantity' => __('quantity'), 'lines.*.unit_cost' => __('unit cost')]);
        $items = [];
        foreach ($this->lines as $i => $l) {
            try {
                $items[] = ['variant_id' => (int) $l['variant_id'], 'quantity' => (int) $l['quantity'], 'unit_cost_minor' => Money::parse($l['unit_cost'], $this->purchase['currency'])];
            } catch (\InvalidArgumentException) {
                throw ValidationException::withMessages(["lines.$i.unit_cost" => __('Enter a valid amount.')]);
            }
        }
        $p = $inv->receivePurchase($this->business(), [
            'branch_id' => $this->assertBranch($this->branchId), 'supplier_id' => $this->purchase['supplier_id'] ?: null,
            'reference' => $this->purchase['reference'] ?: null, 'currency' => $this->purchase['currency'],
            'paid' => (bool) $this->purchase['paid'], 'note' => $this->purchase['note'] ?: null, 'items' => $items,
        ], auth()->user());
        $this->lines = [['variant_id' => '', 'quantity' => '', 'unit_cost' => '']];
        $this->purchase['reference'] = '';
        $this->purchase['note'] = '';
        $this->toast(__('Stock received: :total.', ['total' => money($p->total_minor, $p->currency)]));
        $this->tab = 'purchases';
    }

    public function doTransfer(InventoryService $inv): void
    {
        $this->authorizeTo('inventory.manage');
        $this->validate(['transfer.variant_id' => ['required', 'integer'], 'transfer.from' => ['required', 'integer'], 'transfer.to' => ['required', 'integer', 'different:transfer.from'],
            'transfer.quantity' => ['required', 'integer', 'min:1'], 'transfer.note' => ['nullable', 'string', 'max:200']]);
        $v = ProductVariant::query()->findOrFail((int) $this->transfer['variant_id']);
        $inv->transfer($this->business(), $v, $this->assertBranch((int) $this->transfer['from']), $this->assertBranch((int) $this->transfer['to']),
            (int) $this->transfer['quantity'], $this->transfer['note'] ?: null, auth()->user());
        $this->transfer = ['variant_id' => '', 'from' => '', 'to' => '', 'quantity' => '', 'note' => ''];
        $this->toast(__('Stock transferred.'));
    }

    public function editSupplier(?int $id = null): void
    {
        $this->authorizeTo('inventory.manage');
        $this->supplierId = $id;
        $s = $id ? Supplier::query()->findOrFail($id) : null;
        $this->supplier = $s ? $s->only(['name', 'contact_person', 'phone', 'address', 'note']) : ['name' => '', 'contact_person' => '', 'phone' => '', 'address' => '', 'note' => ''];
        $this->supplier = array_map(fn ($v) => (string) $v, $this->supplier);
        $this->showSupplier = true;
    }

    public function saveSupplier(): void
    {
        $this->authorizeTo('inventory.manage');
        $data = $this->validate(['supplier.name' => ['required', 'string', 'max:120'], 'supplier.contact_person' => ['nullable', 'string', 'max:120'],
            'supplier.phone' => ['nullable', 'string', 'max:32'], 'supplier.address' => ['nullable', 'string', 'max:250'], 'supplier.note' => ['nullable', 'string', 'max:1000']])['supplier'];
        $this->supplierId ? Supplier::query()->findOrFail($this->supplierId)->update($data) : $this->business()->suppliers()->create($data);
        $this->showSupplier = false;
        $this->toast(__('Supplier saved.'));
    }

    public function deleteSupplier(int $id): void
    {
        $this->authorizeTo('inventory.manage');
        Supplier::query()->findOrFail($id)->delete();
        $this->toast(__('Supplier removed.'));
    }

    public function render(InventoryService $inv)
    {
        $b = $this->business();
        $s = trim($this->search);
        $like = '%'.str_replace(['%', '_'], ['\%', '\_'], $s).'%';
        $data = ['branches' => $this->branches(), 'canManage' => $this->can('inventory.manage'), 'symbol' => config("kbi.currencies.{$b->base_currency}.symbol")];

        if ($this->tab === 'stock') {
            $allTracked = ProductVariant::query()->where('is_active', true)
                ->whereHas('product', fn ($q) => $q->whereNull('archived_at')->where('track_stock', true)->where('type', 'goods'))
                ->with('product')
                ->withSum(['stockLevels as stock' => fn ($q) => $q->where('branch_id', $this->branchId)], 'quantity')
                ->orderBy('product_id')
                ->get();

            $data['totalSkus'] = $allTracked->count();
            $data['valuation'] = $allTracked->sum(fn ($v) => max(0, (int) $v->stock) * $v->cost_minor);
            $data['lowCount'] = $allTracked->filter(fn ($v) => (int) $v->stock <= 0 || ($v->low_stock_threshold !== null && (int) $v->stock <= $v->low_stock_threshold))->count();

            $filtered = $allTracked->filter(function ($v) use ($s) {
                if ($s !== '') {
                    $needle = mb_strtolower($s);
                    $hay = mb_strtolower(implode(' ', array_filter([
                        $v->product?->name_en,
                        $v->product?->name_km,
                        $v->name_en,
                        $v->sku,
                    ])));
                    if (! str_contains($hay, $needle)) {
                        return false;
                    }
                }
                $qty = (int) $v->stock;
                $isOut = $qty <= 0;
                $isLow = ! $isOut && $v->low_stock_threshold !== null && $qty <= $v->low_stock_threshold;

                return match ($this->statusFilter) {
                    'in' => ! $isOut && ! $isLow,
                    'low' => $isLow || $isOut,
                    'out' => $isOut,
                    default => true,
                };
            })->values();

            $perPage = 40;
            $page = $this->getPage();
            $data['variants'] = new \Illuminate\Pagination\LengthAwarePaginator(
                $filtered->forPage($page, $perPage)->values(),
                $filtered->count(),
                $perPage,
                $page,
                ['path' => request()->url(), 'query' => request()->query()]
            );
        } elseif ($this->tab === 'movements') {
            $data['movements'] = InventoryMovement::query()->with(['variant.product', 'branch', 'user'])
                ->when($this->branchIds(), fn ($q, $ids) => $q->whereIn('branch_id', $ids))
                ->when($s !== '', fn ($q) => $q->whereHas('variant.product', fn ($q) => $q->where('name_en', 'like', $like)->orWhere('name_km', 'like', $like)))
                ->latest('id')->paginate(40);
        } elseif ($this->tab === 'purchases') {
            $data['purchases'] = Purchase::query()->with(['supplier', 'branch'])->withCount('items')->latest('received_at')->paginate(30);
        } elseif ($this->tab === 'suppliers') {
            $data['suppliers'] = $b->suppliers()->withCount('purchases')->orderBy('name')->get();
        }
        if (in_array($this->tab, ['receive', 'transfer'], true)) {
            $data['variantOptions'] = ProductVariant::query()->where('is_active', true)
                ->whereHas('product', fn ($q) => $q->whereNull('archived_at')->where('track_stock', true))->with('product')->get()
                ->sortBy(fn ($v) => $v->label())->values();
            $data['suppliersList'] = $b->suppliers()->orderBy('name')->get();
        }

        return view('livewire.portal.inventory', $data);
    }
}
