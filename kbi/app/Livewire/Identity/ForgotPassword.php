<?php

namespace App\Livewire\Identity;

use Illuminate\Support\Facades\Password;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Str;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Component;

#[Layout('components.layouts.auth')]
#[Title('Reset password')]
class ForgotPassword extends Component
{
    public string $email = '';

    public bool $sent = false;

    public function send(): void
    {
        $this->validate(['email' => ['required', 'email']]);
        $key = 'forgot:'.request()->ip();
        if (! RateLimiter::tooManyAttempts($key, 5)) {
            RateLimiter::hit($key, 900);
            Password::sendResetLink(['email' => Str::lower($this->email)]);
        }
        // Same response whether or not the account exists (no user enumeration).
        $this->sent = true;
    }

    public function render()
    {
        return view('livewire.identity.forgot-password');
    }
}
