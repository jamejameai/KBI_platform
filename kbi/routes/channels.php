<?php

use App\Models\User;
use App\Support\Permissions;
use Illuminate\Support\Facades\Broadcast;

// Live order updates: only active members of that business with order access.
Broadcast::channel('business.{businessId}.orders', function (User $user, int $businessId) {
    $m = $user->membershipFor($businessId);

    return $m && (Permissions::allows($m, 'orders.view') || Permissions::allows($m, 'kitchen.view'));
});
