<?php

namespace App\Http\Controllers;

use App\Models\Order;

class ReceiptController extends Controller
{
    public function __invoke(string $order)
    {
        $o = Order::query()->with(['items.modifiers', 'payments' => fn ($q) => $q->where('status', 'verified'), 'table', 'branch', 'placedBy'])->findOrFail($order);
        abort_unless(auth()->user()->membershipFor($o->business_id)?->canAccessBranch($o->branch_id), 403);

        return view('portal.receipt', ['order' => $o, 'business' => tenant()]);
    }
}
