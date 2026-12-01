<?php

use App\Http\Middleware\EnsureBusinessMember;
use App\Http\Middleware\EnsureBusinessPermission;
use App\Http\Middleware\EnsureCapability;
use App\Http\Middleware\EnsurePlatformAdmin;
use App\Http\Middleware\EnsureUserActive;
use App\Http\Middleware\SecurityHeaders;
use App\Http\Middleware\SetLocale;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;
use Illuminate\Routing\Middleware\SubstituteBindings;
use Illuminate\Support\Facades\Route;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        commands: __DIR__.'/../routes/console.php',
        channels: __DIR__.'/../routes/channels.php',
        health: '/up',
        then: function (): void {
            Route::middleware([SubstituteBindings::class, SecurityHeaders::class])
                ->group(__DIR__.'/../routes/telegram.php');
            Route::middleware([SubstituteBindings::class, SecurityHeaders::class])
                ->group(__DIR__.'/../routes/mobile.php');
        },
    )
    ->withMiddleware(function (Middleware $middleware): void {
        $middleware->web(append: [SetLocale::class, EnsureUserActive::class, SecurityHeaders::class]);
        $middleware->alias([
            'tenant' => EnsureBusinessMember::class,
            'can.do' => EnsureBusinessPermission::class,
            'capability' => EnsureCapability::class,
            'platform.admin' => EnsurePlatformAdmin::class,
        ]);
        $middleware->redirectGuestsTo(fn () => route('login'));
        $middleware->redirectUsersTo(fn () => route('app.dashboard'));
        $middleware->encryptCookies(except: ['kbi_locale']);
        // Trust the reverse proxy (HTTPS terminated upstream). Restrict in production via TRUSTED_PROXIES.
        $middleware->trustProxies(at: env('TRUSTED_PROXIES', '127.0.0.1'));
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        $exceptions->shouldRenderJsonWhen(
            fn (Request $request) => $request->is('api/*') || $request->is('tg/api/*') || $request->is('webhooks/*') || $request->expectsJson(),
        );
        // Never echo internal details to users; Laravel hides traces when APP_DEBUG=false.
        $exceptions->dontFlash(['password', 'password_confirmation', 'current_password', 'telegram_bot_token', 'custom_bot_token', 'payway_api_key']);
    })->create();
