<div class="card card-pad sm:p-8">
    <h1 class="text-2xl font-bold">{{ __('Create your business') }}</h1>
    <p class="mt-1 text-muted">{{ __('Free to start. No card needed.') }}</p>
    <form wire:submit="register" class="mt-6 space-y-4" novalidate>
        <x-field :label="__('Business name')" for="business_name" error="business_name">
            <input id="business_name" wire:model="business_name" class="input" autocomplete="organization" required>
        </x-field>
        <x-field :label="__('Type of business')" for="type" error="business_type_id">
            <select id="type" wire:model="business_type_id" class="input">
                @foreach ($types as $t)
                    <option value="{{ $t->id }}">{{ loc($t) }}</option>
                @endforeach
            </select>
        </x-field>
        <div class="grid sm:grid-cols-2 gap-4">
            <x-field :label="__('Your name')" for="name" error="name">
                <input id="name" wire:model="name" class="input" autocomplete="name" required>
            </x-field>
            <x-field :label="__('Phone (optional)')" for="phone" error="phone">
                <input id="phone" wire:model="phone" class="input" type="tel" autocomplete="tel" inputmode="tel">
            </x-field>
        </div>
        <x-field :label="__('Email')" for="email" error="email">
            <input id="email" type="email" wire:model="email" class="input" autocomplete="email" required>
        </x-field>
        <x-field :label="__('Password')" for="password" error="password" :hint="__('At least 10 characters with letters and numbers.')">
            <input id="password" type="password" wire:model="password" class="input" autocomplete="new-password" required>
        </x-field>
        <button type="submit" class="btn btn-primary btn-lg w-full" wire:loading.attr="disabled">
            <span wire:loading.remove wire:target="register">{{ __('Create business') }}</span>
            <span wire:loading wire:target="register" class="inline-flex items-center gap-2">{{ icon_svg('loader-circle', 'h-4 w-4 animate-spin') }} {{ __('Setting up…') }}</span>
        </button>
    </form>
    <p class="mt-6 text-center text-sm text-muted">{{ __('Already have an account?') }} <a href="{{ route('login') }}" class="font-semibold text-ink underline underline-offset-4">{{ __('Log in') }}</a></p>
</div>
