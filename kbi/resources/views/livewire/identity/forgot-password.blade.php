<div class="card card-pad sm:p-8">
    <h1 class="text-2xl font-bold">{{ __('Reset your password') }}</h1>
    @if ($sent)
        <p class="mt-3 text-[15px]">{{ __('If an account exists for that email, we have sent a reset link. Check your inbox.') }}</p>
        <a href="{{ route('login') }}" class="btn btn-secondary w-full mt-6">{{ __('Back to log in') }}</a>
    @else
        <p class="mt-1 text-muted">{{ __('Enter your email and we will send you a link.') }}</p>
        <form wire:submit="send" class="mt-6 space-y-4">
            <x-field :label="__('Email')" for="email" error="email">
                <input id="email" type="email" wire:model="email" class="input" autocomplete="email" required>
            </x-field>
            <button class="btn btn-primary btn-lg w-full" wire:loading.attr="disabled">{{ __('Send reset link') }}</button>
        </form>
    @endif
</div>
