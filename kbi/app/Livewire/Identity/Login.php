<?php

namespace App\Livewire\Identity;

use Illuminate\Auth\Events\Lockout;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Locked;
use Livewire\Attributes\Title;
use Livewire\Component;

/** Log-in card, used as the /login page and inside the pop-up on public site pages (`modal`). */
#[Layout('components.layouts.auth', ['wide' => true])]
#[Title('Log in')]
class Login extends Component
{
    public string $email = '';

    public string $password = '';

    public bool $remember = false;

    #[Locked]
    public bool $modal = false;

    public function mount(bool $modal = false): void
    {
        $this->modal = $modal;
    }

    public function login()
    {
        $this->validate(['email' => ['required', 'string', 'email'], 'password' => ['required', 'string']]);
        $key = 'login:'.Str::lower($this->email).'|'.request()->ip();
        if (RateLimiter::tooManyAttempts($key, 5)) {
            event(new Lockout(request()));
            throw ValidationException::withMessages(['email' => __('Too many attempts. Try again in :s seconds.', ['s' => RateLimiter::availableIn($key)])]);
        }
        if (! Auth::attempt(['email' => Str::lower($this->email), 'password' => $this->password], $this->remember)) {
            RateLimiter::hit($key, 60);
            throw ValidationException::withMessages(['email' => __('These credentials do not match our records.')]);
        }
        RateLimiter::clear($key);
        $user = Auth::user();
        if (! $user->isActive()) {
            Auth::logout();
            throw ValidationException::withMessages(['email' => __('This account has been suspended.')]);
        }
        session()->regenerate();
        if ($user->locale) {
            session(['locale' => $user->locale]);
        }

        $target = $user->isPlatformAdmin() && ! $user->activeMemberships()->exists() ? route('admin.overview') : route('app.dashboard');

        return $this->redirectIntended($target);
    }

    public function render()
    {
        return view('livewire.identity.login', ['slides' => [
            ['video' => 'story-login', 'pos' => '50% 50%',
                'title' => __('Pick up where you left off'), 'sub' => __("Today's sales and orders, ready when you log in.")],
        ]]);
    }
}
