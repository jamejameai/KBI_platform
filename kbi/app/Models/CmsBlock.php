<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\Cache;

class CmsBlock extends Model
{
    protected $guarded = ['id'];

    protected function casts(): array
    {
        return ['is_published' => 'boolean'];
    }

    /**
     * Published blocks for a page keyed by `key`.
     *
     * Only plain arrays are cached: the cache refuses to unserialize objects
     * (config cache.serializable_classes = false), so models are rebuilt here.
     */
    public static function forPage(string $page): Collection
    {
        $rows = Cache::remember("cms:$page", 300, fn () => static::query()
            ->where('page', $page)->where('is_published', true)->orderBy('sort')->get()
            ->map(fn (self $b) => $b->getAttributes())->values()->all());

        return static::hydrate(is_array($rows) ? $rows : [])->keyBy('key');
    }

    protected static function booted(): void
    {
        static::saved(fn (self $b) => Cache::forget("cms:{$b->page}"));
        static::deleted(fn (self $b) => Cache::forget("cms:{$b->page}"));
    }

    public function title(): ?string
    {
        return loc($this, 'title');
    }

    public function body(): ?string
    {
        return loc($this, 'body');
    }
}
