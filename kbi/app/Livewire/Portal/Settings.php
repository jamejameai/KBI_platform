<?php

namespace App\Livewire\Portal;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Branch;
use App\Models\BusinessType;
use App\Models\Plan;
use App\Models\SupportRequest;
use App\Services\AuditLogger;
use App\Services\EntitlementService;
use App\Services\ExchangeRateService;
use App\Services\ImageOptimizer;
use App\Services\TelegramNotifier;
use Illuminate\Validation\ValidationException;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;
use Livewire\WithFileUploads;

#[Layout('components.layouts.portal')]
#[Title('Settings')]
class Settings extends Component
{
    use InteractsWithBusiness, WithFileUploads;

    protected string $permission = 'settings.manage';

    #[Url]
    public string $tab = 'profile';

    public array $profile = [];

    public array $ops = [];

    public array $hours = [];

    public string $rate = '';

    public array $pay = [];

    public string $paywayKey = '';

    public array $notify = [];

    public string $telegramToken = '';

    public $logo;

    public $banner;

    public $branchId = null;

    public array $branch = ['name' => '', 'address' => '', 'phone' => ''];

    public function mount(): void
    {
        $b = $this->business();
        $this->profile = array_map(fn ($v) => (string) $v, $b->only(['name', 'name_km', 'description', 'description_km', 'phone', 'email', 'address', 'business_type_id', 'default_locale']));
        $this->ops = ['allow_negative_stock' => $b->allow_negative_stock, 'stock_deduction' => $b->stock_deduction,
            'tax_rate' => rtrim(rtrim(number_format($b->tax_rate_bp / 100, 2, '.', ''), '0'), '.'), 'tax_inclusive' => $b->tax_inclusive];
        $days = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
        $this->hours = collect($days)->mapWithKeys(fn ($d) => [$d => $b->business_hours[$d] ?? ['open' => '07:00', 'close' => '21:00', 'closed' => false]])->all();
        $this->rate = $b->currentRate();
        $this->pay = ['methods' => $b->enabledPaymentMethods(), 'khqr_account_id' => (string) $b->khqr_account_id,
            'khqr_merchant_name' => (string) $b->khqr_merchant_name, 'payway_merchant_id' => (string) $b->payway_merchant_id];
        $this->notify = ['notify_telegram_orders' => $b->notify_telegram_orders, 'telegram_chat_id' => (string) $b->telegram_chat_id];
    }

    public function saveProfile(AuditLogger $audit, ImageOptimizer $img): void
    {
        $data = $this->validate([
            'profile.name' => ['required', 'string', 'max:120'], 'profile.name_km' => ['nullable', 'string', 'max:120'],
            'profile.description' => ['nullable', 'string', 'max:1000'], 'profile.description_km' => ['nullable', 'string', 'max:1000'],
            'profile.phone' => ['nullable', 'string', 'max:32'], 'profile.email' => ['nullable', 'email', 'max:190'],
            'profile.address' => ['nullable', 'string', 'max:250'], 'profile.business_type_id' => ['required', 'exists:business_types,id'],
            'profile.default_locale' => ['required', 'in:en,km'],
            'hours.*.open' => ['nullable', 'date_format:H:i'], 'hours.*.close' => ['nullable', 'date_format:H:i'], 'hours.*.closed' => ['boolean'],
            'logo' => ['nullable', 'image', 'mimes:jpg,jpeg,png,webp', 'max:2048'], 'banner' => ['nullable', 'image', 'mimes:jpg,jpeg,png,webp', 'max:4096'],
        ]);
        $b = $this->business();
        $b->fill(array_map(fn ($v) => $v === '' ? null : $v, $data['profile']));
        $b->business_hours = $this->hours;
        if ($this->logo) {
            $b->logo_path = $img->storePublic($this->logo, "logos/{$b->id}", 400);
        }
        if ($this->banner) {
            $b->banner_path = $img->storePublic($this->banner, "banners/{$b->id}", 1600);
        }
        $b->save();
        $this->reset('logo', 'banner');
        $audit->business('settings.profile_updated', $b);
        $this->toast(__('Business profile saved.'));
    }

    public function saveOps(AuditLogger $audit): void
    {
        $this->validate(['ops.allow_negative_stock' => ['boolean'], 'ops.stock_deduction' => ['required', 'in:on_accept,on_complete'],
            'ops.tax_rate' => ['required', 'numeric', 'min:0', 'max:50'], 'ops.tax_inclusive' => ['boolean']]);
        $b = $this->business();
        $b->forceFill(['allow_negative_stock' => (bool) $this->ops['allow_negative_stock'], 'stock_deduction' => $this->ops['stock_deduction'],
            'tax_rate_bp' => (int) round(((float) $this->ops['tax_rate']) * 100), 'tax_inclusive' => (bool) $this->ops['tax_inclusive']])->save();
        $audit->business('settings.operations_updated', $b, $this->ops);
        $this->toast(__('Settings saved.'));
    }

    public function saveRate(ExchangeRateService $svc): void
    {
        $svc->set($this->business(), $this->rate, auth()->user());
        $this->toast(__('Exchange rate updated. Past transactions keep the rate they used.'));
    }

    public function savePayments(AuditLogger $audit): void
    {
        $this->validate(['pay.methods' => ['array'], 'pay.methods.*' => ['in:'.implode(',', array_keys(config('kbi.payment_methods')))],
            'pay.khqr_account_id' => ['nullable', 'string', 'max:120'], 'pay.khqr_merchant_name' => ['nullable', 'string', 'max:120'],
            'pay.payway_merchant_id' => ['nullable', 'string', 'max:120'], 'paywayKey' => ['nullable', 'string', 'max:500']]);
        $methods = array_values(array_unique(array_merge(['cash'], $this->pay['methods'])));
        if (in_array('khqr', $methods, true) && ! $this->pay['khqr_account_id']) {
            throw ValidationException::withMessages(['pay.khqr_account_id' => __('Enter your Bakong / KHQR account ID to accept KHQR.')]);
        }
        $b = $this->business();
        $b->forceFill(['payment_methods' => $methods, 'khqr_account_id' => $this->pay['khqr_account_id'] ?: null,
            'khqr_merchant_name' => $this->pay['khqr_merchant_name'] ?: null, 'payway_merchant_id' => $this->pay['payway_merchant_id'] ?: null]);
        if ($this->paywayKey !== '') {
            $b->payway_api_key = $this->paywayKey; // encrypted at rest, never shown again
        }
        $b->save();
        $this->paywayKey = '';
        $audit->business('settings.payments_updated', $b, ['methods' => $methods]);
        $this->toast(__('Payment settings saved.'));
    }

    public function saveNotifications(AuditLogger $audit): void
    {
        $this->validate(['notify.notify_telegram_orders' => ['boolean'], 'notify.telegram_chat_id' => ['nullable', 'regex:/^-?[0-9]{3,20}$/'],
            'telegramToken' => ['nullable', 'regex:/^[0-9]{5,15}:[A-Za-z0-9_-]{20,60}$/']], [], ['telegramToken' => __('bot token')]);
        $b = $this->business();
        $b->forceFill(['notify_telegram_orders' => (bool) $this->notify['notify_telegram_orders'], 'telegram_chat_id' => $this->notify['telegram_chat_id'] ?: null]);
        if ($this->telegramToken !== '') {
            $b->telegram_bot_token = $this->telegramToken;
        }
        $b->save();
        $this->telegramToken = '';
        $audit->business('settings.notifications_updated', $b);
        $this->toast(__('Notification settings saved.'));
    }

    public function testTelegram(TelegramNotifier $tg): void
    {
        $ok = $tg->send($this->business(), '✅ KBI test message for '.$this->business()->name);
        $this->toast($ok ? __('Test message sent.') : __('Could not send. Check the bot token and chat ID.'), $ok ? 'success' : 'error');
    }

    public function editBranch($id = null): void
    {
        $br = $id ? Branch::query()->findOrFail($id) : null;
        $this->branchId = $br?->id ?? 'new';
        $this->branch = ['name' => $br->name ?? '', 'address' => (string) ($br->address ?? ''), 'phone' => (string) ($br->phone ?? '')];
    }

    public function saveBranch(EntitlementService $ent, AuditLogger $audit): void
    {
        $data = $this->validate(['branch.name' => ['required', 'string', 'max:120'], 'branch.address' => ['nullable', 'string', 'max:250'], 'branch.phone' => ['nullable', 'string', 'max:32']])['branch'];
        $b = $this->business();
        if ($this->branchId === 'new') {
            if (! $ent->withinLimit($b, 'max_branches', $b->branches()->where('is_active', true)->count())) {
                throw ValidationException::withMessages(['branch.name' => __('Your plan’s branch limit has been reached.')]);
            }
            $br = $b->branches()->create($data + ['is_active' => true, 'is_main' => false]);
        } else {
            $br = Branch::query()->findOrFail((int) $this->branchId);
            $br->update($data);
        }
        $audit->business('settings.branch_saved', $br);
        $this->branchId = null;
        $this->toast(__('Branch saved.'));
    }

    public function toggleBranch(int $id): void
    {
        $br = Branch::query()->findOrFail($id);
        abort_if($br->is_main, 422, __('The main branch cannot be disabled.'));
        $br->update(['is_active' => ! $br->is_active]);
    }

    public function requestPlan(int $planId): void
    {
        $plan = Plan::query()->where('is_active', true)->where('is_public', true)->findOrFail($planId);
        $sr = new SupportRequest(['subject' => 'Plan change request: '.$plan->name_en,
            'body' => "Please move {$this->business()->name} to the {$plan->name_en} plan."]);
        $sr->business_id = $this->business()->id;
        $sr->user_id = auth()->id();
        $sr->save();
        $this->toast(__('Request sent. The KBI team will confirm payment details with you.'));
    }

    public function grantSupport(int $hours, AuditLogger $audit): void
    {
        abort_unless(in_array($hours, [0, 24, 72], true), 422);
        $b = $this->business();
        $b->forceFill(['support_access_until' => $hours ? now()->addHours($hours) : null])->save();
        $audit->business($hours ? 'support.access_granted' : 'support.access_revoked', $b, ['hours' => $hours]);
        $this->toast($hours ? __('Support access granted for :h hours.', ['h' => $hours]) : __('Support access revoked.'));
    }

    public function render(EntitlementService $ent)
    {
        $b = $this->business();
        $data = ['b' => $b, 'types' => BusinessType::query()->orderBy('sort')->get()];
        if ($this->tab === 'rate') {
            $data['rates'] = $b->exchangeRates()->with('setter')->latest('effective_at')->limit(20)->get();
        }
        if ($this->tab === 'branches') {
            $data['branches'] = $b->branches()->orderByDesc('is_main')->orderBy('name')->get();
        }
        if ($this->tab === 'plan') {
            $data['sub'] = $ent->subscription($b);
            $data['plan'] = $ent->effectivePlan($b);
            $data['lapsed'] = $ent->isLapsed($b);
            $data['plans'] = Plan::query()->where('is_active', true)->where('is_public', true)->with('entitlements')->orderBy('sort')->get();
            $data['usage'] = ['max_branches' => $b->branches()->where('is_active', true)->count(), 'max_employees' => $b->memberships()->where('status', 'active')->count(),
                'max_products' => $b->products()->whereNull('archived_at')->count()];
        }

        return view('livewire.portal.settings', $data);
    }
}
