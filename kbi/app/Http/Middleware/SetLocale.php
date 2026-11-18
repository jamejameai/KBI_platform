<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;

class SetLocale
{
    public function handle(Request $request, Closure $next)
    {
        $supported = array_keys(config('kbi.locales'));
        $locale = $request->session()->get('locale')
            ?? $request->user()?->locale
            ?? $request->cookie('kbi_locale')
            ?? config('app.locale');
        if (! in_array($locale, $supported, true)) {
            $locale = 'en';
        }
        app()->setLocale($locale);
        Carbon::setLocale($locale);

        return $next($request);
    }
}
