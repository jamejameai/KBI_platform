<?php

use App\Http\Controllers\Api\MobileOrderController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| Stateless KBI Mobile App Orders Bridge API
|--------------------------------------------------------------------------
| Authenticated via SHA-256 hashed Bearer tokens stored in mobile_api_tokens.
| Lets the KBI Flutter mobile app receive live Telegram Mini App, Digital Menu
| and Online Store orders with sound alerts and 1-tap order status updates.
*/

Route::prefix('api/mobile')->name('mobile.api.')->group(function () {
    Route::post('/login', [MobileOrderController::class, 'login'])
        ->middleware('throttle:15,1')
        ->name('login');
    Route::post('/register', [MobileOrderController::class, 'register'])
        ->middleware('throttle:15,1')
        ->name('register');
    Route::post('/logout', [MobileOrderController::class, 'logout'])
        ->middleware('throttle:30,1')
        ->name('logout');
    Route::get('/orders', [MobileOrderController::class, 'orders'])
        ->middleware('throttle:120,1')
        ->name('orders.index');
    Route::post('/orders/{orderId}/status', [MobileOrderController::class, 'updateStatus'])
        ->whereNumber('orderId')
        ->middleware('throttle:60,1')
        ->name('orders.status');
});
