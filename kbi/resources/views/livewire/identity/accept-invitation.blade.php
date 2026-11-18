<div class="card card-pad sm:p-8">
    @if (! $inv)
        <h1 class="text-2xl font-bold">{{ __('Invitation not valid') }}</h1>
        <p class="mt-2 text-muted">{{ __('This invitation has expired, was revoked, or was already used. Ask the business owner to send a new one.') }}</p>
        <a href="{{ route('home') }}" class="btn btn-secondary w-full mt-6">{{ __('Go to KBI') }}</a>
    @else
        <p class="eyebrow">{{ __('Invitation') }}</p>
        <h1 class="mt-1 text-2xl font-bold">{{ __('Join :shop', ['shop' => $inv->business->name]) }}</h1>
        <p class="mt-1 text-muted">{{ __('Role: :role · :email', ['role' => __(ucfirst($inv->role)), 'email' => $inv->email]) }}</p>

        @if ($wrongUser)
            <p class="mt-6 text-[15px]">{{ __('You are logged in with a different email. Log out, then open this link again.') }}</p>
            <form method="POST" action="{{ route('logout') }}" class="mt-4">@csrf<button class="btn btn-secondary w-full">{{ __('Log out') }}</button></form>
        @elseif (auth()->check() || $exists)
            <button wire:click="accept" class="btn btn-primary btn-lg w-full mt-6">{{ auth()->check() ? __('Accept and continue') : __('Log in to accept') }}</button>
        @else
            <form wire:submit="accept" class="mt-6 space-y-4">
                <x-field :label="__('Your name')" for="name" error="name"><input id="name" wire:model="name" class="input" autocomplete="name" required></x-field>
                <x-field :label="__('Create a password')" for="password" error="password" :hint="__('At least 10 characters with letters and numbers.')">
                    <input id="password" type="password" wire:model="password" class="input" autocomplete="new-password" required>
                </x-field>
                <button class="btn btn-primary btn-lg w-full" wire:loading.attr="disabled">{{ __('Join team') }}</button>
            </form>
        @endif
    @endif
</div>
