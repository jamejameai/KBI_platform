<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;

class SwitchBusinessController extends Controller
{
    public function __invoke(Request $request, string $business)
    {
        $m = $request->user()->activeMemberships()->whereHas('business', fn ($q) => $q->where('slug', $business))->first();
        abort_unless($m, 404);
        $request->session()->put('business_id', $m->business_id);
        $request->user()->forceFill(['current_business_id' => $m->business_id])->save();

        return redirect()->route('app.dashboard');
    }
}
