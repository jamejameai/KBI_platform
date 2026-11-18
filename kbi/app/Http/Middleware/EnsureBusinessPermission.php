<?php

namespace App\Http\Middleware;

use App\Support\CurrentBusiness;
use App\Support\Permissions;
use Closure;
use Illuminate\Http\Request;

/** Usage: ->middleware('can.do:products.manage') */
class EnsureBusinessPermission
{
    public function __construct(private CurrentBusiness $tenant) {}

    public function handle(Request $request, Closure $next, string $permission)
    {
        if (! $this->tenant->has() || ! Permissions::allows($this->tenant->membership(), $permission)) {
            abort(403, __('You do not have permission to do this.'));
        }

        return $next($request);
    }
}
