<?php

namespace App\Livewire\Portal;

use App\Http\Controllers\TableQrController;
use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\ModifierGroup;
use App\Models\ModifierOption;
use App\Models\Product;
use App\Models\ProductCategory;
use App\Services\AuditLogger;
use App\Services\EntitlementService;
use App\Support\Money;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;

#[Layout('components.layouts.portal')]
#[Title('Digital menu')]
class MenuBuilder extends Component
{
    use InteractsWithBusiness;

    protected string $permission = 'menu.manage';

    #[Url]
    public string $tab = 'items';

    // categories
    public string $catName = '';

    public string $catNameKm = '';

    // modifier group editor
    public $groupId = null;

    public array $group = [];

    public array $options = [];

    public array $channels = [];

    public function mount(): void
    {
        $b = $this->business();
        $this->channels = $b->only(['menu_published', 'qr_ordering_enabled', 'online_ordering_enabled', 'takeaway_enabled', 'pickup_enabled', 'delivery_enabled', 'order_tracking_enabled']);
    }

    public function addCategory(): void
    {
        $this->validate(['catName' => ['required', 'string', 'max:80'], 'catNameKm' => ['nullable', 'string', 'max:80']]);
        $this->business()->categories()->create(['name_en' => $this->catName, 'name_km' => $this->catNameKm ?: null, 'sort' => $this->business()->categories()->max('sort') + 1]);
        $this->reset('catName', 'catNameKm');
        $this->toast(__('Category added.'));
    }

    public function toggleCategory(int $id): void
    {
        $c = ProductCategory::query()->findOrFail($id);
        $c->update(['show_on_menu' => ! $c->show_on_menu]);
    }

    public function moveCategory(int $id, int $dir): void
    {
        $cats = $this->business()->categories()->orderBy('sort')->orderBy('id')->get()->values();
        $i = $cats->search(fn ($c) => $c->id === $id);
        $j = $i + $dir;
        if ($i === false || $j < 0 || $j >= $cats->count()) {
            return;
        }
        DB::transaction(function () use ($cats, $i, $j) {
            $order = $cats->pluck('id')->all();
            [$order[$i], $order[$j]] = [$order[$j], $order[$i]];
            foreach ($order as $pos => $cid) {
                ProductCategory::query()->whereKey($cid)->update(['sort' => $pos]);
            }
        });
    }

    public function deleteCategory(int $id): void
    {
        ProductCategory::query()->findOrFail($id)->delete(); // products keep existing, uncategorised
        $this->toast(__('Category removed.'));
    }

    public function toggleItem(int $id, string $field): void
    {
        abort_unless(in_array($field, ['show_on_menu', 'is_available'], true), 422);
        $p = Product::query()->whereNull('archived_at')->findOrFail($id);
        $p->forceFill([$field => ! $p->{$field}])->save();
    }

    public function editGroup($id = null): void
    {
        $g = $id ? ModifierGroup::query()->with('options')->findOrFail($id) : null;
        $this->groupId = $g?->id ?? 'new';
        $this->group = ['name_en' => $g->name_en ?? '', 'name_km' => (string) ($g->name_km ?? ''), 'min_select' => $g->min_select ?? 0, 'max_select' => $g->max_select ?? 1];
        $cur = $this->currency();
        $this->options = $g ? $g->options->map(fn ($o) => ['id' => $o->id, 'name_en' => $o->name_en, 'name_km' => (string) $o->name_km,
            'price' => Money::toDecimalString($o->price_delta_minor, $cur), 'is_default' => $o->is_default, 'is_available' => $o->is_available])->all()
            : [['id' => null, 'name_en' => '', 'name_km' => '', 'price' => '0', 'is_default' => false, 'is_available' => true]];
    }

    public function addOption(): void
    {
        $this->options[] = ['id' => null, 'name_en' => '', 'name_km' => '', 'price' => '0', 'is_default' => false, 'is_available' => true];
    }

    public function removeOption(int $i): void
    {
        unset($this->options[$i]);
        $this->options = array_values($this->options);
    }

    public function saveGroup(): void
    {
        $this->validate([
            'group.name_en' => ['required', 'string', 'max:80'], 'group.name_km' => ['nullable', 'string', 'max:80'],
            'group.min_select' => ['required', 'integer', 'min:0', 'max:20'], 'group.max_select' => ['required', 'integer', 'min:1', 'max:20', 'gte:group.min_select'],
            'options' => ['required', 'array', 'min:1', 'max:30'], 'options.*.name_en' => ['required', 'string', 'max:80'],
            'options.*.name_km' => ['nullable', 'string', 'max:80'], 'options.*.price' => ['required', 'regex:/^-?[0-9.,]+$/'],
        ], [], ['options.*.name_en' => __('option name'), 'group.max_select' => __('maximum')]);
        $cur = $this->currency();
        DB::transaction(function () use ($cur) {
            $g = $this->groupId !== 'new' ? ModifierGroup::query()->findOrFail((int) $this->groupId) : new ModifierGroup;
            $g->business_id ??= $this->business()->id;
            $g->fill(['name_en' => $this->group['name_en'], 'name_km' => $this->group['name_km'] ?: null,
                'min_select' => (int) $this->group['min_select'], 'max_select' => (int) $this->group['max_select']])->save();
            $keep = [];
            foreach (array_values($this->options) as $i => $o) {
                try {
                    $delta = Money::parse($o['price'], $cur);
                } catch (\InvalidArgumentException) {
                    throw ValidationException::withMessages(["options.$i.price" => __('Enter a valid price.')]);
                }
                $opt = ! empty($o['id']) ? $g->options()->find($o['id']) : null;
                $opt ??= new ModifierOption(['modifier_group_id' => $g->id]);
                $opt->business_id ??= $g->business_id;
                $opt->fill(['name_en' => $o['name_en'], 'name_km' => $o['name_km'] ?: null, 'price_delta_minor' => $delta,
                    'is_default' => (bool) $o['is_default'], 'is_available' => (bool) $o['is_available'], 'sort' => $i])->save();
                $keep[] = $opt->id;
            }
            // Removed options are deleted; past orders keep their own snapshot of the option.
            $g->options()->whereNotIn('id', $keep)->delete();
        });
        $this->groupId = null;
        $this->toast(__('Options saved.'));
    }

    public function deleteGroup(int $id): void
    {
        ModifierGroup::query()->findOrFail($id)->delete();
        $this->toast(__('Option group removed.'));
    }

    public function saveChannels(AuditLogger $audit, EntitlementService $ent): void
    {
        $b = $this->business();
        $data = $this->validate(['channels.*' => ['boolean']])['channels'] ?? [];
        $data = array_map('boolval', array_intersect_key($data, array_flip(['menu_published', 'qr_ordering_enabled', 'online_ordering_enabled',
            'takeaway_enabled', 'pickup_enabled', 'delivery_enabled', 'order_tracking_enabled'])));
        if (($data['online_ordering_enabled'] ?? false) && ! $ent->allows($b, 'online_store')) {
            throw ValidationException::withMessages(['channels.online_ordering_enabled' => __('The online store is not included in your plan.')]);
        }
        $b->forceFill($data)->save();
        $audit->business('menu.channels_updated', $b, $data);
        $this->toast(__('Menu settings saved.'));
    }

    public function render()
    {
        $b = $this->business();
        $data = ['b' => $b];
        if ($this->tab === 'items') {
            $data['products'] = Product::query()->whereNull('archived_at')->with(['category', 'defaultVariant'])->orderBy('product_category_id')->orderBy('sort')->orderBy('name_en')->get();
        }
        if ($this->tab === 'categories') {
            $data['categories'] = $b->categories()->withCount('products')->orderBy('sort')->orderBy('id')->get();
        }
        if ($this->tab === 'options') {
            $data['groups'] = $b->modifierGroups()->with('options')->withCount('products')->orderBy('sort')->get();
        }
        if ($this->tab === 'publish') {
            $data['menuUrl'] = route('menu.show', $b->slug);
            $data['storeUrl'] = route('store.show', $b->slug);
            $data['qr'] = TableQrController::svgFor($data['menuUrl'], 200);
            $data['onlineAllowed'] = app(EntitlementService::class)->allows($b, 'online_store');
        }

        return view('livewire.portal.menu-builder', $data);
    }
}
