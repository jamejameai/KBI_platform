<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class ApkRelease extends Model
{
    protected $guarded = ['id', 'download_count'];

    protected function casts(): array
    {
        return ['is_active' => 'boolean', 'released_at' => 'datetime'];
    }

    public static function current(): ?self
    {
        return static::query()->where('is_active', true)->latest('build_number')->first();
    }
}
