<?php

namespace App\Livewire\Portal\Products;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Product;
use App\Services\ProductService;
use App\Support\Money;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Locked;
use Livewire\Component;
use Livewire\WithFileUploads;

#[Layout('components.layouts.portal')]
class Form extends Component
{
    use InteractsWithBusiness, WithFileUploads;

    protected string $permission = 'products.manage';

    #[Locked]
    public ?int $productId = null;

    public string $name_en = '';

    public string $name_km = '';

    public string $description_en = '';

    public string $description_km = '';

    public ?int $product_category_id = null;

    public string $type = 'goods';

    public bool $is_available = true;

    public bool $show_on_menu = false;

    public bool $track_stock = true;

    public ?int $duration_minutes = null;

    public array $variants = [];

    public array $modifier_group_ids = [];

    public $image;

    public ?string $imageUrl = null;

    public string $newCategory = '';

    public function mount(?string $product = null): void
    {
        $this->authorizeTo('products.manage');
        $cur = $this->currency();
        if ($product) {
            $p = Product::query()->with(['variants' => fn ($q) => $q->where('is_active', true), 'modifierGroups'])->findOrFail($product);
            $this->productId = $p->id;
            $this->fill($p->only(['name_en', 'type', 'is_available', 'show_on_menu', 'track_stock', 'duration_minutes', 'product_category_id']));
            $this->name_km = (string) $p->name_km;
            $this->description_en = (string) $p->description_en;
            $this->description_km = (string) $p->description_km;
            $this->imageUrl = $p->imageUrl();
            $this->modifier_group_ids = $p->modifierGroups->pluck('id')->map(fn ($id) => (string) $id)->all();
            $this->variants = $p->variants->map(fn ($v) => [
                'id' => $v->id, 'name_en' => $v->is_default && $p->variants->count() === 1 ? '' : $v->name_en, 'name_km' => (string) $v->name_km,
                'sku' => (string) $v->sku, 'barcode' => (string) $v->barcode,
                'price' => Money::toDecimalString($v->price_minor, $cur), 'cost' => Money::toDecimalString($v->cost_minor, $cur),
                'low_stock_threshold' => $v->low_stock_threshold, 'initial_stock' => null,
            ])->values()->all();
        }
        if (! $this->variants) {
            $this->addVariant();
        }
        $this->show_on_menu = $this->productId ? $this->show_on_menu : $this->business()->hasCapability('menu');
    }

    public function addVariant(): void
    {
        $this->variants[] = ['id' => null, 'name_en' => '', 'name_km' => '', 'sku' => '', 'barcode' => '', 'price' => '', 'cost' => '', 'low_stock_threshold' => null, 'initial_stock' => null];
    }

    public function removeVariant(int $i): void
    {
        if (count($this->variants) > 1) {
            unset($this->variants[$i]);
            $this->variants = array_values($this->variants);
        }
    }

    public function addCategory(): void
    {
        $this->authorizeTo('products.manage');
        $this->validate(['newCategory' => ['required', 'string', 'max:80']]);
        $c = $this->business()->categories()->create(['name_en' => trim($this->newCategory), 'sort' => $this->business()->categories()->count()]);
        $this->product_category_id = $c->id;
        $this->newCategory = '';
    }

    public function save(ProductService $svc)
    {
        $this->authorizeTo('products.manage');
        $data = $this->validate([
            'name_en' => ['required', 'string', 'max:120'],
            'name_km' => ['nullable', 'string', 'max:120'],
            'description_en' => ['nullable', 'string', 'max:1000'],
            'description_km' => ['nullable', 'string', 'max:1000'],
            'product_category_id' => ['nullable', 'integer'],
            'type' => ['required', 'in:goods,service'],
            'is_available' => ['boolean'], 'show_on_menu' => ['boolean'], 'track_stock' => ['boolean'],
            'duration_minutes' => ['nullable', 'integer', 'min:5', 'max:600'],
            'variants' => ['required', 'array', 'min:1', 'max:30'],
            'variants.*.name_en' => [count($this->variants) > 1 ? 'required' : 'nullable', 'string', 'max:80'],
            'variants.*.name_km' => ['nullable', 'string', 'max:80'],
            'variants.*.sku' => ['nullable', 'string', 'max:64'],
            'variants.*.barcode' => ['nullable', 'string', 'max:64'],
            'variants.*.price' => ['required', 'regex:/^[0-9០-៩.,]+$/'],
            'variants.*.cost' => ['nullable', 'regex:/^[0-9០-៩.,]+$/'],
            'variants.*.low_stock_threshold' => ['nullable', 'integer', 'min:0', 'max:1000000'],
            'variants.*.initial_stock' => ['nullable', 'integer', 'min:0', 'max:1000000'],
            'modifier_group_ids' => ['array'], 'modifier_group_ids.*' => ['integer'],
            'image' => ['nullable', 'image', 'mimes:jpg,jpeg,png,webp', 'max:'.config('kbi.uploads.image_max_kb')],
        ], [], ['variants.*.price' => __('price'), 'variants.*.name_en' => __('option name')]);

        $product = $this->productId ? Product::query()->findOrFail($this->productId) : null;
        $saved = $svc->save($this->business(), $product, collect($data)->except('image')->all(), auth()->user(), $this->image);
        session()->flash('toast', $product ? __('Product updated.') : __('Product added.'));

        return $this->redirectRoute('app.products', navigate: true);
    }

    public function render()
    {
        $b = $this->business();

        return view('livewire.portal.products.form', [
            'categories' => $b->categories()->orderBy('sort')->get(),
            'groups' => $b->hasCapability('menu') ? $b->modifierGroups()->orderBy('sort')->get() : collect(),
            'symbol' => config("kbi.currencies.{$b->base_currency}.symbol"),
            'variantsEnabled' => $b->hasCapability('variants') || count($this->variants) > 1,
        ])->title($this->productId ? __('Edit product') : __('New product'));
    }
}
