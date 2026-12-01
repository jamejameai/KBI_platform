<?php

use App\Models\Business;
use App\Support\CurrentBusiness;
use App\Support\Money;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Carbon;
use Illuminate\Support\HtmlString;

if (! function_exists('money')) {
    function money(?int $minor, ?string $currency = null): string
    {
        $tenant = app(CurrentBusiness::class);
        $currency ??= $tenant->has() ? $tenant->get()->base_currency : 'USD';

        return Money::format((int) $minor, $currency);
    }
}

if (! function_exists('tenant')) {
    function tenant(): ?Business
    {
        $t = app(CurrentBusiness::class);

        return $t->has() ? $t->get() : null;
    }
}

if (! function_exists('loc')) {
    /** Pick the Khmer or English column of a bilingual model attribute. */
    function loc(mixed $model, string $field = 'name'): ?string
    {
        if ($model === null) {
            return null;
        }
        // Read raw attributes only — never resolve methods/relations (CmsBlock has body() and body_en).
        $get = $model instanceof Model
            ? fn (string $k) => $model->getAttributes()[$k] ?? null
            : fn (string $k) => data_get($model, $k);
        $km = $get($field.'_km');
        $en = $get($field.'_en') ?? $get($field);

        return app()->getLocale() === 'km' ? ($km ?: $en) : ($en ?: $km);
    }
}

if (! function_exists('icon_svg')) {
    /** Inline a vendored Lucide icon (ISC). Decorative by default. */
    function icon_svg(string $name, string $class = 'h-5 w-5', ?string $label = null): HtmlString
    {
        static $cache = [];
        if (! isset($cache[$name])) {
            $path = resource_path('svg/lucide/'.basename($name).'.svg');
            $svg = is_file($path) ? (string) file_get_contents($path) : '';
            $svg = preg_replace(['/<!--.*?-->/s', '/\s*class="[^"]*"/', '/\s*width="24"/', '/\s*height="24"/'], '', $svg);
            $cache[$name] = trim(preg_replace('/\s+/', ' ', $svg));
        }
        $a11y = $label ? 'role="img" aria-label="'.e($label).'"' : 'aria-hidden="true" focusable="false"';
        $classes = trim('kbi-icon '.$class);

        return new HtmlString(preg_replace('/^<svg/', '<svg class="'.e($classes).'" '.$a11y, $cache[$name], 1));
    }
}

if (! function_exists('local_time')) {
    function local_time($dt, string $format = 'd M Y, H:i'): string
    {
        if (! $dt) {
            return '—';
        }

        return Carbon::parse($dt)->timezone(config('app.timezone'))
            ->locale(app()->getLocale())->translatedFormat($format);
    }
}
