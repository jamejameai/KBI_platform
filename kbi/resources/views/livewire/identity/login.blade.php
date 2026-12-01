<x-auth.card>
    <x-slot:media><x-auth.media :slides="$slides" /></x-slot:media>

    <div class="auth-panel is-centered">
        <div class="auth-head">
            @if ($modal)
                <h2 id="login-title" class="auth-title">{{ __('Welcome back') }}</h2>
            @else
                <h1 id="login-title" class="auth-title">{{ __('Welcome back') }}</h1>
            @endif
            <p class="auth-sub">{{ __('Log in to manage your business.') }}</p>
        </div>

        <form wire:submit="login" class="auth-form" novalidate>
            <x-field :label="__('Email')" for="login-email" error="email">
                <input id="login-email" type="email" wire:model="email" class="input" autocomplete="email" inputmode="email" required
                       @unless ($modal) autofocus @endunless
                       @error('email') aria-invalid="true" aria-describedby="login-email-error" @enderror>
            </x-field>
            <div>
                <div class="flex items-baseline justify-between gap-3">
                    <label for="login-password" class="label">{{ __('Password') }}</label>
                    <a href="{{ route('password.request') }}" class="auth-link text-[13px]">{{ __('Forgot password?') }}</a>
                </div>
                <x-auth.password id="login-password" model="password" autocomplete="current-password" />
                @error('password')<p class="error" id="login-password-error">{{ $message }}</p>@enderror
            </div>
            <label class="inline-flex items-center gap-2.5 text-sm cursor-pointer select-none">
                <input type="checkbox" wire:model="remember" class="checkbox"> {{ __('Remember me') }}
            </label>
            <button type="submit" class="btn btn-primary btn-lg w-full mt-2" wire:loading.attr="disabled" wire:target="login">
                <span wire:loading.remove wire:target="login">{{ __('Log in') }}</span>
                <span wire:loading wire:target="login" class="inline-flex items-center gap-2">{{ icon_svg('loader-circle', 'h-4 w-4 animate-spin') }} {{ __('Checking…') }}</span>
            </button>
        </form>

        <p class="auth-foot">{{ __('New to KBI?') }} <a href="{{ route('register') }}" class="auth-link font-semibold">{{ __('Create your business') }}</a></p>
    </div>
</x-auth.card>
