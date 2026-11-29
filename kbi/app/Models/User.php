<?php

namespace App\Models;

use App\Support\Permissions;
use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;

class User extends Authenticatable
{
    /** @use HasFactory<UserFactory> */
    use HasFactory, Notifiable;

    protected $fillable = ['name', 'email', 'phone', 'password', 'locale'];

    /** Mirror DB defaults so freshly created models behave correctly before a reload. */
    protected $attributes = ['status' => 'active', 'locale' => 'en', 'is_platform_admin' => false];

    protected $hidden = ['password', 'remember_token'];

    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'last_login_at' => 'datetime',
            'password' => 'hashed',
            'is_platform_admin' => 'boolean',
        ];
    }

    public function memberships(): HasMany
    {
        return $this->hasMany(Membership::class);
    }

    public function telegramAccount(): HasOne
    {
        return $this->hasOne(TelegramAccount::class);
    }

    public function activeMemberships(): HasMany
    {
        return $this->memberships()->where('status', 'active')
            ->whereHas('business', fn ($q) => $q->whereNull('deleted_at'));
    }

    public function membershipFor(Business|int $business): ?Membership
    {
        $id = $business instanceof Business ? $business->id : $business;

        return $this->activeMemberships()->where('business_id', $id)->first();
    }

    public function canInBusiness(string $permission, ?Business $business = null): bool
    {
        $business ??= tenant();
        if (! $business) {
            return false;
        }

        return Permissions::allows($this->membershipFor($business), $permission);
    }

    public function isPlatformAdmin(): bool
    {
        return $this->is_platform_admin && $this->status === 'active';
    }

    public function isActive(): bool
    {
        return $this->status === 'active';
    }
}
