<?php

use App\Http\Controllers\Telegram\OwnerMiniAppController;
use App\Http\Controllers\Telegram\StorefrontMiniAppController;
use App\Http\Controllers\Telegram\WebhookController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| Stateless Telegram Webhooks & Mini App JSON Endpoints
|--------------------------------------------------------------------------
| Runs without web session / CSRF cookies so Telegram Web, iOS, Android,
| and Desktop clients work cleanly inside iframes. Authenticated owner
| routes verify Telegram's HMAC-SHA256 initData on every request.
*/

Route::prefix('webhooks/telegram')->name('telegram.webhook.')->group(function () {
    Route::post('/main', [WebhookController::class, 'main'])
        ->middleware('throttle:120,1')
        ->name('main');
    Route::post('/display', [WebhookController::class, 'display'])
        ->middleware('throttle:120,1')
        ->name('display');
    Route::post('/shop/{business:slug}', [WebhookController::class, 'shop'])
        ->middleware('throttle:120,1')
        ->name('shop');
});

Route::prefix('tg/api/connect')->name('telegram.api.connect.')->middleware('throttle:60,1')->group(function () {
    Route::post('/status', [OwnerMiniAppController::class, 'status'])->name('status');
    Route::post('/login', [OwnerMiniAppController::class, 'login'])->name('login');
    Route::post('/register', [OwnerMiniAppController::class, 'register'])->name('register');
    Route::post('/businesses', [OwnerMiniAppController::class, 'createBusiness'])->name('businesses.create');
    Route::post('/businesses/{business:slug}/select', [OwnerMiniAppController::class, 'selectBusiness'])->name('businesses.select');
    Route::post('/businesses/{business:slug}/settings', [OwnerMiniAppController::class, 'updateSettings'])->name('businesses.settings');
    Route::post('/businesses/{business:slug}/custom-bot', [OwnerMiniAppController::class, 'connectCustomBot'])->name('businesses.custom_bot.connect');
    Route::post('/businesses/{business:slug}/custom-bot/sync', [OwnerMiniAppController::class, 'syncCustomBot'])->name('businesses.custom_bot.sync');
    Route::delete('/businesses/{business:slug}/custom-bot', [OwnerMiniAppController::class, 'disconnectCustomBot'])->name('businesses.custom_bot.disconnect');
    Route::post('/businesses/{business:slug}/products', [OwnerMiniAppController::class, 'listProducts'])->name('businesses.products.index');
    Route::post('/businesses/{business:slug}/products/create', [OwnerMiniAppController::class, 'createProduct'])->name('businesses.products.create');
    Route::patch('/businesses/{business:slug}/products/{productId}', [OwnerMiniAppController::class, 'updateProduct'])->whereNumber('productId')->name('businesses.products.update');
    Route::delete('/account', [OwnerMiniAppController::class, 'disconnectAccount'])->name('account.disconnect');
});

Route::post('/tg/shop/{business:slug}/order', [StorefrontMiniAppController::class, 'placeOrder'])
    ->name('telegram.shop.order');

Route::get('/tg/order/{token}', [StorefrontMiniAppController::class, 'orderStatus'])
    ->where('token', '[A-Za-z0-9]{32}')
    ->middleware('throttle:60,1')
    ->name('telegram.order.status');
