<?php

namespace App\Models;

use App\Support\Money;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Support\Facades\Storage;

class Business extends Model
{
    use SoftDeletes;

    protected $guarded = ['id', 'owner_user_id', 'status', 'suspended_reason', 'is_demo', 'next_order_number', 'support_access_until'];

    /** Mirror DB defaults so freshly created models behave correctly before a reload. */
    protected $attributes = [
        'status' => 'active', 'base_currency' => 'USD', 'timezone' => 'Asia/Phnom_Penh', 'default_locale' => 'km',
        'allow_negative_stock' => false, 'stock_deduction' => 'on_complete', 'tax_rate_bp' => 0, 'tax_inclusive' => true,
        'menu_published' => false, 'qr_ordering_enabled' => true, 'online_ordering_enabled' => false, 'takeaway_enabled' => true,
        'pickup_enabled' => true, 'delivery_enabled' => false, 'order_tracking_enabled' => true, 'notify_telegram_orders' => false,
        'is_demo' => false, 'next_order_number' => 1,
    ];

    protected function casts(): array
    {
        return [
            'is_demo' => 'boolean',
            'allow_negative_stock' => 'boolean',
            'tax_inclusive' => 'boolean',
            'business_hours' => 'array',
            'menu_published' => 'boolean',
            'qr_ordering_enabled' => 'boolean',
            'online_ordering_enabled' => 'boolean',
            'takeaway_enabled' => 'boolean',
            'pickup_enabled' => 'boolean',
            'delivery_enabled' => 'boolean',
            'order_tracking_enabled' => 'boolean',
            'payment_methods' => 'array',
            'payway_api_key' => 'encrypted',
            'notify_telegram_orders' => 'boolean',
            'telegram_bot_token' => 'encrypted',
            'support_access_until' => 'datetime',
        ];
    }

    public function getRouteKeyName(): string
    {
        return 'slug';
    }

    public function type(): BelongsTo
    {
        return $this->belongsTo(BusinessType::class, 'business_type_id');
    }

    public function owner(): BelongsTo
    {
        return $this->belongsTo(User::class, 'owner_user_id');
    }

    public function branches(): HasMany
    {
        return $this->hasMany(Branch::class);
    }

    public function mainBranch(): HasOne
    {
        return $this->hasOne(Branch::class)->where('is_main', true);
    }

    public function memberships(): HasMany
    {
        return $this->hasMany(Membership::class);
    }

    public function invitations(): HasMany
    {
        return $this->hasMany(Invitation::class);
    }

    public function subscriptions(): HasMany
    {
        return $this->hasMany(Subscription::class);
    }

    public function subscription(): HasOne
    {
        return $this->hasOne(Subscription::class)->latestOfMany();
    }

    public function categories(): HasMany
    {
        return $this->hasMany(ProductCategory::class);
    }

    public function products(): HasMany
    {
        return $this->hasMany(Product::class);
    }

    public function variants(): HasMany
    {
        return $this->hasMany(ProductVariant::class);
    }

    public function modifierGroups(): HasMany
    {
        return $this->hasMany(ModifierGroup::class);
    }

    public function tables(): HasMany
    {
        return $this->hasMany(DiningTable::class);
    }

    public function orders(): HasMany
    {
        return $this->hasMany(Order::class);
    }

    public function customers(): HasMany
    {
        return $this->hasMany(Customer::class);
    }

    public function expenses(): HasMany
    {
        return $this->hasMany(Expense::class);
    }

    public function expenseCategories(): HasMany
    {
        return $this->hasMany(ExpenseCategory::class);
    }

    public function exchangeRates(): HasMany
    {
        return $this->hasMany(ExchangeRate::class);
    }

    public function suppliers(): HasMany
    {
        return $this->hasMany(Supplier::class);
    }

    public function telegramMiniApp(): HasOne
    {
        return $this->hasOne(TelegramMiniApp::class);
    }

    public function hasCapability(string $capability): bool
    {
        return in_array($capability, $this->type?->capabilities ?? [], true);
    }

    public function isActive(): bool
    {
        return $this->status === 'active';
    }

    /** Current KHR-per-USD rate as a decimal string. */
    public function currentRate(): string
    {
        $rate = ExchangeRate::withoutGlobalScopes()->where('business_id', $this->id)
            ->where('effective_at', '<=', now())->latest('effective_at')->latest('id')->value('khr_per_usd');

        return Money::normalizeRate($rate ?: config('kbi.fallback_khr_per_usd'));
    }

    public function hasOwnRate(): bool
    {
        return ExchangeRate::withoutGlobalScopes()->where('business_id', $this->id)->exists();
    }

    public function enabledPaymentMethods(): array
    {
        return $this->payment_methods ?: ['cash'];
    }

    public function logoUrl(): ?string
    {
        return $this->logo_path ? Storage::disk('public')->url($this->logo_path) : null;
    }

    public function bannerUrl(): ?string
    {
        return $this->banner_path ? Storage::disk('public')->url($this->banner_path) : null;
    }

    public function displayName(): string
    {
        return app()->getLocale() === 'km' && $this->name_km ? $this->name_km : $this->name;
    }

    public function supportAccessActive(): bool
    {
        return $this->support_access_until && $this->support_access_until->isFuture();
    }
}
