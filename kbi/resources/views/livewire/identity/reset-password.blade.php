<div class="card card-pad sm:p-8">
    <h1 class="text-2xl font-bold">{{ __('Choose a new password') }}</h1>
    <form wire:submit="resetPassword" class="mt-6 space-y-4">
        <x-field :label="__('Email')" for="email" error="email">
            <input id="email" type="email" wire:model="email" class="input" autocomplete="email" required>
        </x-field>
        <x-field :label="__('New password')" for="password" error="password">
            <input id="password" type="password" wire:model="password" class="input" autocomplete="new-password" required>
        </x-field>
        <x-field :label="__('Confirm password')" for="password_confirmation">
            <input id="password_confirmation" type="password" wire:model="password_confirmation" class="input" autocomplete="new-password" required>
        </x-field>
        <button class="btn btn-primary btn-lg w-full" wire:loading.attr="disabled">{{ __('Save password') }}</button>
    </form>
</div>
