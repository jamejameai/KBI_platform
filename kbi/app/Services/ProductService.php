<?php

namespace App\Services;

use App\Models\Business;
use App\Models\InventoryMovement;
use App\Models\OrderItem;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\User;
use App\Support\Money;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpFoundation\StreamedResponse;

class ProductService
{
    public const CSV_COLUMNS = ['name_en', 'name_km', 'category', 'sku', 'barcode', 'price', 'cost', 'stock', 'low_stock_threshold', 'show_on_menu'];

    public function __construct(private InventoryService $inventory, private EntitlementService $entitlements,
        private ImageOptimizer $images, private AuditLogger $audit) {}

    /**
     * Create or update a product with its variants. Price changes never touch
     * past orders, which keep their own snapshots.
     *
     * @param  array{variants: list<array{id?:int|null, name_en?:string, name_km?:string|null, sku?:string|null, barcode?:string|null, price:string, cost?:string|null, low_stock_threshold?:int|null, initial_stock?:int|null}>, modifier_group_ids?: list<int>}  $data
     */
    public function save(Business $b, ?Product $product, array $data, User $by, ?UploadedFile $image = null): Product
    {
        $isNew = $product === null;
        if ($isNew && ! $this->entitlements->withinLimit($b, 'max_products', $b->products()->whereNull('archived_at')->count())) {
            throw ValidationException::withMessages(['name_en' => __('Your plan’s product limit has been reached. Archive products or upgrade your plan.')]);
        }
        $variants = array_values($data['variants'] ?? []);
        if (! $variants) {
            throw ValidationException::withMessages(['variants' => __('A product needs a price.')]);
        }
        $cur = $b->base_currency;

        return DB::transaction(function () use ($b, $product, $data, $image, $isNew, $variants, $cur) {
            $product ??= new Product;
            $product->fill(collect($data)->only(['name_en', 'name_km', 'description_en', 'description_km', 'type',
                'is_available', 'show_on_menu', 'track_stock', 'duration_minutes', 'sort'])->all());
            $product->product_category_id = ! empty($data['product_category_id'])
                ? $b->categories()->whereKey($data['product_category_id'])->value('id') : null;
            if ($product->type === 'service') {
                $product->track_stock = false;
            }
            $product->business_id ??= $b->id;
            if ($image) {
                if ($product->image_path) {
                    Storage::disk('public')->delete($product->image_path);
                }
                $product->image_path = $this->images->storePublic($image, "products/{$b->id}");
            }
            $product->save();

            $keep = [];
            foreach ($variants as $i => $v) {
                $variant = ! empty($v['id']) ? $product->variants()->whereKey($v['id'])->first() : null;
                $variant ??= new ProductVariant(['product_id' => $product->id]);
                $variant->business_id ??= $b->id;
                try {
                    $price = Money::parse($v['price'], $cur);
                    $cost = isset($v['cost']) && $v['cost'] !== '' ? Money::parse($v['cost'], $cur) : null;
                } catch (\InvalidArgumentException) {
                    throw ValidationException::withMessages(["variants.$i.price" => __('Enter a valid price.')]);
                }
                if ($price < 0 || ($cost !== null && $cost < 0)) {
                    throw ValidationException::withMessages(["variants.$i.price" => __('Prices cannot be negative.')]);
                }
                $this->assertUnique($b, 'sku', $v['sku'] ?? null, $variant->id, "variants.$i.sku");
                $this->assertUnique($b, 'barcode', $v['barcode'] ?? null, $variant->id, "variants.$i.barcode");
                $variant->fill([
                    'name_en' => $i === 0 && count($variants) === 1 ? 'Default' : ($v['name_en'] ?? 'Option '.($i + 1)),
                    'name_km' => $v['name_km'] ?? null,
                    'sku' => ($v['sku'] ?? null) ?: null,
                    'barcode' => ($v['barcode'] ?? null) ?: null,
                    'price_minor' => $price,
                    'low_stock_threshold' => isset($v['low_stock_threshold']) && $v['low_stock_threshold'] !== '' ? (int) $v['low_stock_threshold'] : null,
                    'is_default' => $i === 0,
                    'is_active' => true,
                    'sort' => $i,
                ]);
                if ($cost !== null) {
                    $variant->cost_minor = $cost;
                }
                $variant->save();
                $keep[] = $variant->id;

                $opening = (int) ($v['initial_stock'] ?? 0);
                if ($opening > 0 && $variant->wasRecentlyCreated && $product->track_stock) {
                    $branchId = $b->branches()->where('is_main', true)->value('id');
                    $this->inventory->move($b, $branchId, $variant, $opening, 'opening', $product, $variant->cost_minor, 'Opening stock');
                }
            }
            // Variants removed in the form are deactivated, never deleted (history).
            $product->variants()->whereNotIn('id', $keep)->update(['is_active' => false, 'is_default' => false]);

            if (array_key_exists('modifier_group_ids', $data)) {
                $ids = $b->modifierGroups()->whereIn('id', $data['modifier_group_ids'] ?? [])->pluck('id')->all();
                $product->modifierGroups()->sync(collect($ids)->mapWithKeys(fn ($id, $i) => [$id => ['sort' => $i]])->all());
            }
            $this->audit->business($isNew ? 'product.created' : 'product.updated', $product, ['name' => $product->name_en], $b->id);

            return $product->fresh(['variants', 'modifierGroups']);
        });
    }

    private function assertUnique(Business $b, string $col, ?string $value, ?int $ignoreId, string $field): void
    {
        if (! $value) {
            return;
        }
        $exists = ProductVariant::withoutGlobalScopes()->where('business_id', $b->id)->where($col, $value)
            ->when($ignoreId, fn ($q) => $q->where('id', '!=', $ignoreId))->exists();
        if ($exists) {
            throw ValidationException::withMessages([$field => __('This :field is already used by another product.', ['field' => strtoupper($col)])]);
        }
    }

    public function archive(Product $p): void
    {
        $p->forceFill(['archived_at' => now(), 'show_on_menu' => false])->save();
        $this->audit->business('product.archived', $p);
    }

    public function restore(Product $p): void
    {
        $p->forceFill(['archived_at' => null])->save();
        $this->audit->business('product.restored', $p);
    }

    /** Hard delete is only allowed for products with no sales or stock history. */
    public function delete(Product $p): void
    {
        $variantIds = $p->variants()->pluck('id');
        $hasHistory = OrderItem::withoutGlobalScopes()->where('product_id', $p->id)->exists()
            || InventoryMovement::withoutGlobalScopes()->whereIn('product_variant_id', $variantIds)->exists();
        if ($hasHistory) {
            throw ValidationException::withMessages(['product' => __('This product has sales or stock history. Archive it instead.')]);
        }
        DB::transaction(function () use ($p) {
            if ($p->image_path) {
                Storage::disk('public')->delete($p->image_path);
            }
            $this->audit->business('product.deleted', $p, ['name' => $p->name_en]);
            $p->delete();
        });
    }

    public function exportCsv(Business $b): StreamedResponse
    {
        $name = 'products-'.$b->slug.'-'.now()->format('Ymd').'.csv';

        return response()->streamDownload(function () use ($b) {
            $out = fopen('php://output', 'w');
            fwrite($out, "\xEF\xBB\xBF"); // UTF-8 BOM so Excel shows Khmer correctly
            fputcsv($out, self::CSV_COLUMNS);
            $b->products()->whereNull('archived_at')->with(['category', 'variants' => fn ($q) => $q->where('is_active', true)])
                ->withoutGlobalScopes()->orderBy('name_en')->chunk(200, function ($products) use ($out, $b) {
                    foreach ($products as $p) {
                        foreach ($p->variants as $v) {
                            fputcsv($out, [
                                $v->is_default ? $p->name_en : $p->name_en.' / '.$v->name_en, $p->name_km, $p->category?->name_en,
                                $v->sku, $v->barcode, Money::toDecimalString($v->price_minor, $b->base_currency),
                                Money::toDecimalString($v->cost_minor, $b->base_currency), $v->stockAt(),
                                $v->low_stock_threshold, $p->show_on_menu ? 1 : 0,
                            ]);
                        }
                    }
                });
            fclose($out);
        }, $name, ['Content-Type' => 'text/csv; charset=UTF-8']);
    }

    /** @return array{created:int, updated:int, errors: list<string>} */
    public function importCsv(Business $b, UploadedFile $file, User $by): array
    {
        $fh = fopen($file->getRealPath(), 'r');
        $header = fgetcsv($fh);
        if (! $header) {
            return ['created' => 0, 'updated' => 0, 'errors' => [__('The file is empty.')]];
        }
        $header = array_map(fn ($h) => strtolower(trim(preg_replace('/^\xEF\xBB\xBF/', '', (string) $h))), $header);
        if (! in_array('name_en', $header, true) || ! in_array('price', $header, true)) {
            return ['created' => 0, 'updated' => 0, 'errors' => [__('The file needs at least name_en and price columns.')]];
        }
        $created = $updated = 0;
        $errors = [];
        $line = 1;
        while (($row = fgetcsv($fh)) !== false) {
            $line++;
            if ($line > 5001) {
                $errors[] = __('Only the first 5,000 rows were imported.');
                break;
            }
            $r = array_combine($header, array_pad(array_slice($row, 0, count($header)), count($header), null));
            if (trim((string) ($r['name_en'] ?? '')) === '') {
                continue;
            }
            try {
                $existing = ! empty($r['sku']) ? ProductVariant::withoutGlobalScopes()->where('business_id', $b->id)->where('sku', $r['sku'])->first() : null;
                $catId = null;
                if (! empty($r['category'])) {
                    $catId = $b->categories()->firstOrCreate(['name_en' => trim($r['category'])])->id;
                }
                $data = [
                    'name_en' => trim($r['name_en']), 'name_km' => $r['name_km'] ?? null, 'product_category_id' => $catId,
                    'type' => 'goods', 'is_available' => true, 'track_stock' => true,
                    'show_on_menu' => ! empty($r['show_on_menu']) && $r['show_on_menu'] !== '0',
                    'variants' => [[
                        'id' => $existing?->id, 'sku' => $r['sku'] ?? null, 'barcode' => $r['barcode'] ?? null,
                        'price' => (string) $r['price'], 'cost' => $r['cost'] ?? null,
                        'low_stock_threshold' => $r['low_stock_threshold'] ?? null,
                        'initial_stock' => $existing ? 0 : (int) ($r['stock'] ?? 0),
                    ]],
                ];
                $this->save($b, $existing?->product, $data, $by);
                $existing ? $updated++ : $created++;
            } catch (ValidationException $e) {
                $errors[] = __('Row :n: :msg', ['n' => $line, 'msg' => collect($e->errors())->flatten()->first()]);
            }
        }
        fclose($fh);
        $this->audit->business('product.imported', null, compact('created', 'updated'), $b->id);

        return compact('created', 'updated', 'errors');
    }
}
