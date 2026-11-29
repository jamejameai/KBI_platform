<?php

namespace App\Providers;

use App\Events\OrderPlaced;
use App\Http\Middleware\EnsureBusinessMember;
use App\Http\Middleware\EnsureBusinessPermission;
use App\Http\Middleware\EnsureCapability;
use App\Http\Middleware\EnsurePlatformAdmin;
use App\Services\AuditLogger;
use App\Services\EntitlementService;
use App\Services\Telegram\OrderReceiptNotifier;
use App\Support\CurrentBusiness;
use Illuminate\Auth\Events\Failed;
use Illuminate\Auth\Events\Lockout;
use Illuminate\Auth\Events\Login;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Facades\URL;
use Illuminate\Support\ServiceProvider;
use Illuminate\Validation\Rules\Password;
use Livewire\Livewire;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->scoped(CurrentBusiness::class);
        $this->app->scoped(EntitlementService::class);
    }

    public function boot(): void
    {
        Model::preventSilentlyDiscardingAttributes(! $this->app->isProduction());

        if ($this->app->isProduction()) {
            URL::forceScheme('https');
        }

        Password::defaults(fn () => Password::min(10)->letters()->numbers()
            ->when($this->app->isProduction(), fn ($r) => $r->uncompromised()));

        // Route middleware is re-applied to every Livewire update request.
        Livewire::addPersistentMiddleware([
            EnsureBusinessMember::class, EnsureBusinessPermission::class,
            EnsureCapability::class, EnsurePlatformAdmin::class,
        ]);

        RateLimiter::for('public-orders', fn (Request $r) => [
            Limit::perMinute(config('kbi.public_order_rate_per_minute'))->by('ip:'.$r->ip()),
        ]);
        RateLimiter::for('ai-demo', fn (Request $r) => [Limit::perMinute(6)->by($r->ip()), Limit::perDay(60)->by($r->ip())]);
        RateLimiter::for('contact', fn (Request $r) => Limit::perHour(5)->by($r->ip()));
        RateLimiter::for('downloads', fn (Request $r) => Limit::perMinute(10)->by($r->ip()));

        $audit = fn () => app(AuditLogger::class);
        Event::listen(Login::class, function (Login $e) use ($audit) {
            $e->user->forceFill(['last_login_at' => now()])->saveQuietly();
            $audit()->security('auth.login', [], $e->user->id);
        });
        Event::listen(Failed::class, fn (Failed $e) => $audit()->security('auth.failed', ['email' => mb_substr((string) ($e->credentials['email'] ?? ''), 0, 120)], $e->user?->id));
        Event::listen(Lockout::class, fn (Lockout $e) => $audit()->security('auth.lockout', ['email' => mb_substr((string) $e->request->input('email'), 0, 120)]));

        Event::listen(OrderPlaced::class, function (OrderPlaced $e): void {
            if ($e->order->channel !== 'telegram') {
                return;
            }
            $order = $e->order;
            DB::afterCommit(function () use ($order): void {
                try {
                    app(OrderReceiptNotifier::class)->sendToOwners($order);
                } catch (\Throwable) {
                    // Never block order completion if Telegram is unreachable.
                }
            });
        });
    }
}
