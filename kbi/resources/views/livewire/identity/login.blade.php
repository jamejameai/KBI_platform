<div class="card card-pad sm:p-8">
    <h1 class="text-2xl font-bold">{{ __('Welcome back') }}</h1>
    <p class="mt-1 text-muted">{{ __('Log in to manage your business.') }}</p>
    <form wire:submit="login" class="mt-6 space-y-4" novalidate>
        <x-field :label="__('Email')" for="email" error="email">
            <input id="email" type="email" wire:model="email" class="input" autocomplete="email" autofocus required
                   @error('email') aria-invalid="true" aria-describedby="email-error" @enderror>
        </x-field>
        <x-field :label="__('Password')" for="password" error="password">
            <input id="password" type="password" wire:model="password" class="input" autocomplete="current-password" required>
        </x-field>
        <div class="flex items-center justify-between text-sm">
            <label class="inline-flex items-center gap-2 cursor-pointer"><input type="checkbox" wire:model="remember" class="checkbox"> {{ __('Remember me') }}</label>
            <a href="{{ route('password.request') }}" class="font-medium underline underline-offset-4">{{ __('Forgot password?') }}</a>
        </div>
        <button type="submit" class="btn btn-primary btn-lg w-full" wire:loading.attr="disabled">
            <span wire:loading.remove wire:target="login">{{ __('Log in') }}</span>
            <span wire:loading wire:target="login" class="inline-flex items-center gap-2">{{ icon_svg('loader-circle', 'h-4 w-4 animate-spin') }} {{ __('Checking…') }}</span>
        </button>
    </form>
    <p class="mt-6 text-center text-sm text-muted">{{ __('New to KBI?') }} <a href="{{ route('register') }}" class="font-semibold text-ink underline underline-offset-4">{{ __('Create your business') }}</a></p>
</div>
