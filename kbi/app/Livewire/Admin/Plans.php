<?php

namespace App\Livewire\Admin;

use App\Livewire\Admin\Concerns\AdminComponent;
use App\Models\Plan;
use App\Services\AuditLogger;
use App\Services\EntitlementService;
use App\Support\Money;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Component;

/** Plans, prices and entitlements are data — editable here, never hardcoded. */
#[Layout('components.layouts.admin')]
#[Title('Plans')]
class Plans extends Component
{
    use AdminComponent;

    public $editId = null;

    public array $form = [];

    public array $ent = [];

    public function boot(): void
    {
        $this->requireSuper();
    }

    public function edit($id = null): void
    {
        $p = $id ? Plan::with('entitlements')->findOrFail($id) : null;
        $this->editId = $p?->id ?? 'new';
        $this->form = ['slug' => $p->slug ?? '', 'name_en' => $p->name_en ?? '', 'name_km' => $p->name_km ?? '', 'description_en' => (string) ($p->description_en ?? ''),
            'description_km' => (string) ($p->description_km ?? ''), 'price' => $p ? Money::toDecimalString($p->price_minor, $p->currency) : '0', 'currency' => $p->currency ?? 'USD',
            'billing_period_months' => $p->billing_period_months ?? 1, 'trial_days' => $p->trial_days ?? 0, 'is_active' => $p->is_active ?? true,
            'is_public' => $p->is_public ?? true, 'is_default' => $p->is_default ?? false, 'sort' => $p->sort ?? 0];
        $map = $p ? $p->entitlementMap() : [];
        $this->ent = collect(config('kbi.entitlements'))->mapWithKeys(fn ($def, $k) => [$k => $def['type'] === 'feature'
            ? (($map[$k] ?? '0') === '1') : (array_key_exists($k, $map) ? ($map[$k] === null ? '' : (string) $map[$k]) : '')])->all();
    }

    public function save(AuditLogger $audit): void
    {
        $id = $this->editId === 'new' ? null : (int) $this->editId;
        $this->validate([
            'form.slug' => ['required', 'alpha_dash', 'max:40', Rule::unique('plans', 'slug')->ignore($id)],
            'form.name_en' => ['required', 'string', 'max:80'], 'form.name_km' => ['required', 'string', 'max:80'],
            'form.price' => ['required', 'regex:/^[0-9.,]+$/'], 'form.currency' => ['required', 'in:USD,KHR'],
            'form.billing_period_months' => ['required', 'integer', 'min:1', 'max:36'], 'form.trial_days' => ['required', 'integer', 'min:0', 'max:365'],
            'form.sort' => ['integer'], 'ent.*' => ['nullable'],
        ]);
        DB::transaction(function () use ($id, $audit) {
            $p = $id ? Plan::findOrFail($id) : new Plan;
            $p->fill(collect($this->form)->except('price')->all());
            $p->slug = Str::lower($this->form['slug']);
            $p->price_minor = Money::parse($this->form['price'], $this->form['currency']);
            $p->save();
            if ($p->is_default) {
                Plan::where('id', '!=', $p->id)->update(['is_default' => false]);
            }
            foreach (config('kbi.entitlements') as $key => $def) {
                $v = $this->ent[$key] ?? null;
                $value = $def['type'] === 'feature' ? ($v ? '1' : '0') : ($v === '' || $v === null ? null : (string) max(0, (int) $v));
                $p->entitlements()->updateOrCreate(['key' => $key], ['value' => $value]);
            }
            $audit->platform($id ? 'plan.updated' : 'plan.created', $p, ['price' => $p->price_minor, 'slug' => $p->slug]);
        });
        app(EntitlementService::class)->flush();
        $this->editId = null;
        $this->toast('Plan saved.');
    }

    public function render()
    {
        return view('livewire.admin.plans', [
            'plans' => Plan::with('entitlements')->withCount(['entitlements'])->orderBy('sort')->get(),
            'usage' => DB::table('subscriptions')->whereIn('id', DB::table('subscriptions')->selectRaw('MAX(id)')->groupBy('business_id'))
                ->groupBy('plan_id')->selectRaw('plan_id, COUNT(*) c')->pluck('c', 'plan_id'),
        ]);
    }
}
