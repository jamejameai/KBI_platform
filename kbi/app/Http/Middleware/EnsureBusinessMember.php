<?php

namespace App\Http\Middleware;

use App\Models\Business;
use App\Support\CurrentBusiness;
use Closure;
use Illuminate\Http\Request;

/**
 * Resolves the active workspace for the signed-in user, verifies an active
 * membership, and binds the tenant for the rest of the request (including
 * Livewire update requests, via persistent middleware).
 */
class EnsureBusinessMember
{
    public function __construct(private CurrentBusiness $tenant) {}

    public function handle(Request $request, Closure $next)
    {
        $user = $request->user();
        if (! $user) {
            return redirect()->guest(route('login'));
        }

        $id = $request->session()->get('business_id') ?? $user->current_business_id;
        $membership = $id ? $user->membershipFor((int) $id) : null;
        $membership ??= $user->activeMemberships()->oldest('id')->first();

        if (! $membership) {
            return $request->expectsJson() || $request->hasHeader('X-Livewire')
                ? abort(403)
                : redirect()->route('onboarding');
        }

        $business = Business::query()->with('type')->findOrFail($membership->business_id);
        if (! $business->isActive()) {
            abort(response()->view('errors.suspended', ['business' => $business], 403));
        }

        $request->session()->put('business_id', $business->id);
        if ((int) $user->current_business_id !== $business->id) {
            $user->forceFill(['current_business_id' => $business->id])->saveQuietly();
        }
        $this->tenant->set($business, $membership);
        view()->share('currentBusiness', $business);
        view()->share('currentMembership', $membership);

        return $next($request);
    }
}
