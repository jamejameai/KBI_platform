<?php

namespace App\Http\Middleware;

use App\Support\CurrentBusiness;
use Closure;
use Illuminate\Http\Request;

/** Usage: ->middleware('capability:tables') — module must be enabled for the business type. */
class EnsureCapability
{
    public function __construct(private CurrentBusiness $tenant) {}

    public function handle(Request $request, Closure $next, string $capability)
    {
        if (! $this->tenant->has() || ! $this->tenant->get()->hasCapability($capability)) {
            abort(404);
        }

        return $next($request);
    }
}
