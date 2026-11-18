<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Support\Str;

class DiningTable extends TenantModel
{
    use SoftDeletes;

    protected function casts(): array
    {
        return ['is_active' => 'boolean'];
    }

    protected static function booted(): void
    {
        static::creating(fn (self $t) => $t->qr_token ??= self::newToken());
    }

    public static function newToken(): string
    {
        return Str::random(40);
    }

    public function branch(): BelongsTo
    {
        return $this->belongsTo(Branch::class);
    }

    public function menuUrl(): string
    {
        return route('menu.table', [$this->business->slug, $this->qr_token]);
    }
}
