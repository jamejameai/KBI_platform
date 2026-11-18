<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;

/**
 * Platform administration boundary. Being a business owner grants nothing
 * here, and being a platform admin grants nothing inside merchant workspaces.
 */
class EnsurePlatformAdmin
{
    public function handle(Request $request, Closure $next, ?string $role = null)
    {
        $user = $request->user();
        if (! $user || ! $user->isPlatformAdmin()) {
            abort(404); // do not reveal the admin surface
        }
        if ($role === 'super_admin' && $user->platform_role !== 'super_admin') {
            abort(403);
        }

        return $next($request);
    }
}
