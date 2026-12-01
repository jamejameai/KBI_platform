<?php

use App\Http\Controllers\Api\MobileOrderController;
use App\Http\Controllers\ApkDownloadController;
use App\Http\Controllers\ExportController;
use App\Http\Controllers\FileController;
use App\Http\Controllers\LocaleController;
use App\Http\Controllers\LogoutController;
use App\Http\Controllers\ReceiptController;
use App\Http\Controllers\SiteController;
use App\Http\Controllers\SwitchBusinessController;
use App\Http\Controllers\TableQrController;
use App\Http\Controllers\Telegram\OwnerMiniAppController;
use App\Http\Controllers\Telegram\StorefrontMiniAppController;
use App\Livewire\Admin;
use App\Livewire\Identity;
use App\Livewire\Menu;
use App\Livewire\Portal;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| A — Public website
|--------------------------------------------------------------------------
*/
Route::controller(SiteController::class)->group(function () {
    Route::get('/', 'home')->name('home');
    Route::get('/features', 'features')->name('features');
    Route::get('/solutions', 'solutions')->name('solutions');
    Route::get('/pricing', 'pricing')->name('pricing');
    Route::get('/about', 'about')->name('about');
    Route::get('/contact', 'contact')->name('contact');
    Route::get('/demo', 'demo')->name('demo');
    Route::get('/download', 'download')->name('download');
});
Route::get('/download/android/{release}', ApkDownloadController::class)->middleware('throttle:downloads')->name('download.apk');
Route::get('/locale/{locale}', LocaleController::class)->name('locale');

Route::middleware('guest')->group(function () {
    Route::get('/login', Identity\Login::class)->name('login');
    Route::get('/register', Identity\Register::class)->name('register');
    Route::get('/forgot-password', Identity\ForgotPassword::class)->name('password.request');
    Route::get('/reset-password/{token}', Identity\ResetPassword::class)->name('password.reset');
});
Route::get('/invitation/{token}', Identity\AcceptInvitation::class)->name('invitation.show');
Route::post('/logout', LogoutController::class)->middleware('auth')->name('logout');
Route::get('/onboarding', Identity\CreateBusiness::class)->middleware('auth')->name('onboarding');

/*
|--------------------------------------------------------------------------
| D — Public digital menu, storefront & order tracking (no account needed)
|--------------------------------------------------------------------------
*/
Route::get('/m/{business:slug}', Menu\Storefront::class)->name('menu.show');
Route::get('/m/{business:slug}/table/{token}', Menu\Storefront::class)->where('token', '[A-Za-z0-9]{40}')->name('menu.table');
Route::get('/store/{business:slug}', Menu\Storefront::class)->name('store.show');
Route::get('/o/{token}', Menu\OrderTracker::class)->where('token', '[A-Za-z0-9]{32}')->name('order.track');

/*
|--------------------------------------------------------------------------
| E — Telegram Mini Apps (owner connect/builder & customer storefront)
|--------------------------------------------------------------------------
*/
Route::get('/tg/launch', [StorefrontMiniAppController::class, 'launch'])->name('telegram.launch');
Route::get('/tg/connect', [OwnerMiniAppController::class, 'show'])->name('telegram.connect');
Route::get('/tg/shop/{business:slug}', [StorefrontMiniAppController::class, 'shop'])->name('telegram.shop');

/*
|--------------------------------------------------------------------------
| B — Business owner portal (tenant-scoped)
|--------------------------------------------------------------------------
*/
Route::prefix('app')->name('app.')->middleware(['auth', 'tenant'])->group(function () {
    Route::get('/', Portal\Dashboard::class)->name('dashboard');
    Route::post('/switch/{business}', SwitchBusinessController::class)->name('switch');

    Route::middleware('can.do:products.view')->group(function () {
        Route::get('/products', Portal\Products\Index::class)->name('products');
        Route::get('/products/export', [ExportController::class, 'products'])->name('products.export');
    });
    Route::middleware('can.do:products.manage')->group(function () {
        Route::get('/products/create', Portal\Products\Form::class)->name('products.create');
        Route::get('/products/{product}/edit', Portal\Products\Form::class)->name('products.edit');
    });

    Route::get('/inventory', Portal\Inventory::class)->middleware('can.do:inventory.view')->name('inventory');
    Route::get('/pos', Portal\Pos::class)->middleware('can.do:pos.use')->name('pos');
    Route::get('/cash', Portal\CashSessions::class)->middleware('can.do:cash.manage')->name('cash');

    Route::middleware('can.do:orders.view')->group(function () {
        Route::get('/orders', Portal\Orders\Index::class)->name('orders');
        Route::get('/orders/alerts', [MobileOrderController::class, 'portalAlerts'])->name('orders.alerts');
        Route::get('/orders/{order}', Portal\Orders\Show::class)->name('orders.show');
        Route::get('/orders/{order}/receipt', ReceiptController::class)->name('orders.receipt');
    });
    Route::post('/orders/{order}/quick-accept', [MobileOrderController::class, 'portalQuickAccept'])
        ->middleware('can.do:orders.manage')
        ->name('orders.quick_accept');
    Route::get('/kitchen', Portal\Kitchen::class)->middleware(['can.do:kitchen.view', 'capability:kitchen'])->name('kitchen');

    Route::middleware('can.do:expenses.view')->group(function () {
        Route::get('/expenses', Portal\Expenses::class)->name('expenses');
        Route::get('/expenses/{expense}/receipt', [FileController::class, 'expenseReceipt'])->name('expenses.receipt');
    });

    Route::middleware('can.do:customers.view')->group(function () {
        Route::get('/customers', Portal\Customers\Index::class)->name('customers');
        Route::get('/customers/{customer}', Portal\Customers\Show::class)->name('customers.show');
    });
    Route::get('/debts', Portal\Debts::class)->middleware('can.do:debts.manage')->name('debts');

    Route::middleware(['can.do:menu.manage', 'capability:menu'])->group(function () {
        Route::get('/menu', Portal\MenuBuilder::class)->name('menu');
        Route::get('/tables', Portal\Tables::class)->middleware('capability:tables')->name('tables');
        Route::get('/tables/{table}/qr.svg', [TableQrController::class, 'svg'])->middleware('capability:tables')->name('tables.qr');
        Route::get('/tables/print', [TableQrController::class, 'print'])->middleware('capability:tables')->name('tables.print');
    });
    Route::get('/telegram', Portal\TelegramMiniApp::class)->middleware('can.do:menu.manage')->name('telegram');
    Route::get('/appointments', Portal\Appointments::class)->middleware(['can.do:appointments.manage', 'capability:appointments'])->name('appointments');

    Route::middleware('can.do:reports.view')->group(function () {
        Route::get('/reports', Portal\Reports::class)->name('reports');
    });
    Route::get('/reports/export', [ExportController::class, 'report'])->middleware('can.do:reports.export')->name('reports.export');

    Route::get('/assistant', Portal\Assistant::class)->middleware('can.do:ai.use')->name('assistant');
    Route::get('/team', Portal\Team::class)->middleware('can.do:employees.manage')->name('team');
    Route::get('/settings', Portal\Settings::class)->middleware('can.do:settings.manage')->name('settings');
    Route::get('/support', Portal\Support::class)->name('support');
});

/*
|--------------------------------------------------------------------------
| C — KBI platform administration (separate authorization boundary)
|--------------------------------------------------------------------------
*/
Route::prefix('admin')->name('admin.')->middleware(['auth', 'platform.admin'])->group(function () {
    Route::get('/', Admin\Overview::class)->name('overview');
    Route::get('/businesses', Admin\Businesses::class)->name('businesses');
    Route::get('/businesses/{business:id}', Admin\BusinessShow::class)->name('businesses.show');
    Route::get('/users', Admin\Users::class)->name('users');
    Route::get('/plans', Admin\Plans::class)->middleware('platform.admin:super_admin')->name('plans');
    Route::get('/cms', Admin\Cms::class)->name('cms');
    Route::get('/inbox', Admin\Inbox::class)->name('inbox');
    Route::get('/releases', Admin\Releases::class)->middleware('platform.admin:super_admin')->name('releases');
    Route::get('/ai', Admin\Ai::class)->middleware('platform.admin:super_admin')->name('ai');
    Route::get('/audit', Admin\Audit::class)->name('audit');
});
