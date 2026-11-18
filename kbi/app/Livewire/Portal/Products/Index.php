<?php

namespace App\Livewire\Portal\Products;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Product;
use App\Models\StockLevel;
use App\Services\ProductService;
use Illuminate\Validation\ValidationException;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;
use Livewire\WithFileUploads;
use Livewire\WithPagination;

#[Layout('components.layouts.portal')]
#[Title('Products')]
class Index extends Component
{
    use InteractsWithBusiness, WithFileUploads, WithPagination;

    protected string $permission = 'products.view';

    #[Url(except: '')]
    public string $search = '';

    #[Url(except: '')]
    public string $category = '';

    #[Url(except: 'active')]
    public string $status = 'active';

    #[Url(except: 'name')]
    public string $sort = 'name';

    public bool $showImport = false;

    public $csv;

    public ?array $importResult = null;

    public function updating($field): void
    {
        if (in_array($field, ['search', 'category', 'status', 'sort'], true)) {
            $this->resetPage();
        }
    }

    public function archive(int $id, ProductService $svc): void
    {
        $this->authorizeTo('products.manage');
        $svc->archive(Product::query()->findOrFail($id));
        $this->toast(__('Product archived. Its sales history is kept.'));
    }

    public function restore(int $id, ProductService $svc): void
    {
        $this->authorizeTo('products.manage');
        $svc->restore(Product::query()->findOrFail($id));
        $this->toast(__('Product restored.'));
    }

    public function delete(int $id, ProductService $svc): void
    {
        $this->authorizeTo('products.manage');
        try {
            $svc->delete(Product::query()->findOrFail($id));
            $this->toast(__('Product deleted.'));
        } catch (ValidationException $e) {
            $this->toast(collect($e->errors())->flatten()->first(), 'error');
        }
    }

    public function import(ProductService $svc): void
    {
        $this->authorizeTo('products.manage');
        $this->validate(['csv' => ['required', 'file', 'mimes:csv,txt', 'max:2048']]);
        $this->importResult = $svc->importCsv($this->business(), $this->csv, auth()->user());
        $this->reset('csv');
        $this->toast(__(':c created, :u updated.', ['c' => $this->importResult['created'], 'u' => $this->importResult['updated']]));
    }

    public function render()
    {
        $branchIds = $this->branchIds();
        $q = Product::query()->with(['category', 'defaultVariant'])
            ->addSelect(['stock' => StockLevel::query()->withoutGlobalScopes()
                ->selectRaw('COALESCE(SUM(stock_levels.quantity),0)')
                ->join('product_variants', 'product_variants.id', '=', 'stock_levels.product_variant_id')
                ->whereColumn('product_variants.product_id', 'products.id')
                ->when($branchIds, fn ($q) => $q->whereIn('stock_levels.branch_id', $branchIds))])
            ->when($this->status === 'archived', fn ($q) => $q->whereNotNull('archived_at'), fn ($q) => $q->whereNull('archived_at'))
            ->when($this->category !== '', fn ($q) => $q->where('product_category_id', (int) $this->category))
            ->when(trim($this->search) !== '', function ($q) {
                $s = '%'.str_replace(['%', '_'], ['\%', '\_'], trim($this->search)).'%';
                $q->where(fn ($q) => $q->where('name_en', 'like', $s)->orWhere('name_km', 'like', $s)
                    ->orWhereHas('variants', fn ($q) => $q->where('sku', 'like', $s)->orWhere('barcode', 'like', $s)));
            });
        $q = match ($this->sort) {
            'newest' => $q->latest('id'),
            'stock' => $q->orderBy('stock'),
            default => $q->orderBy('name_en'),
        };

        return view('livewire.portal.products.index', [
            'products' => $q->paginate(25),
            'categories' => $this->business()->categories()->orderBy('sort')->get(),
            'canManage' => $this->can('products.manage'),
        ]);
    }
}
