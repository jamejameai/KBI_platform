<?php

namespace App\Livewire\Identity;

use App\Models\BusinessType;
use App\Models\Plan;
use App\Models\User;
use App\Services\BusinessRegistrar;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Str;
use Illuminate\Validation\Rules\Password;
use Illuminate\Validation\ValidationException;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;

#[Layout('components.layouts.auth')]
#[Title('Create your business')]
class Register extends Component
{
    public string $name = '';

    public string $email = '';

    public string $phone = '';

    public string $password = '';

    public string $business_name = '';

    public ?int $business_type_id = null;

    #[Url(as: 'plan')]
    public ?string $planSlug = null;

    /** `?type=<key>` (from "Start free with this setup" on the home page) preselects that business type. */
    public function mount(): void
    {
        $this->business_type_id = BusinessType::query()->where('key', (string) request()->query('type'))->value('id')
            ?? BusinessType::query()->orderBy('sort')->value('id');
    }

    public function register(BusinessRegistrar $registrar)
    {
        $key = 'register:'.request()->ip();
        if (RateLimiter::tooManyAttempts($key, 5)) {
            throw ValidationException::withMessages(['email' => __('Too many sign-ups from this network. Please try again later.')]);
        }
        $data = $this->validate([
            'name' => ['required', 'string', 'max:120'],
            'email' => ['required', 'string', 'email:rfc', 'max:190', 'unique:users,email'],
            'phone' => ['nullable', 'string', 'max:32'],
            'password' => ['required', Password::defaults()],
            'business_name' => ['required', 'string', 'max:120'],
            'business_type_id' => ['required', 'exists:business_types,id'],
        ]);
        RateLimiter::hit($key, 3600);

        $user = DB::transaction(function () use ($data, $registrar) {
            $user = User::create(['name' => $data['name'], 'email' => Str::lower($data['email']), 'phone' => $data['phone'] ?: null,
                'password' => $data['password'], 'locale' => app()->getLocale()]);
            $plan = $this->planSlug ? Plan::query()->where('slug', $this->planSlug)->where('is_active', true)->where('is_public', true)->first() : null;
            $registrar->create($user, ['name' => $data['business_name'], 'business_type_id' => $data['business_type_id'],
                'phone' => $data['phone'] ?: null, 'plan_id' => $plan?->id, 'default_locale' => app()->getLocale()]);

            return $user;
        });

        Auth::login($user);
        session()->regenerate();
        session()->flash('toast', __('Welcome to KBI! Your workspace is ready.'));

        return $this->redirectRoute('app.dashboard');
    }

    public function render()
    {
        return view('livewire.identity.register', ['types' => BusinessType::query()->orderBy('sort')->get()]);
    }
}
