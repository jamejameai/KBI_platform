<div class="card card-pad sm:p-8">
    <h1 class="text-2xl font-bold">{{ __('Set up a business') }}</h1>
    <p class="mt-1 text-muted">{{ __('You can change these details later in Settings.') }}</p>
    <form wire:submit="create" class="mt-6 space-y-4">
        <x-field :label="__('Business name')" for="name" error="name"><input id="name" wire:model="name" class="input" required></x-field>
        <x-field :label="__('Type of business')" for="type" error="business_type_id">
            <select id="type" wire:model="business_type_id" class="input">
                @foreach ($types as $t)<option value="{{ $t->id }}">{{ loc($t) }}</option>@endforeach
            </select>
        </x-field>
        <x-field :label="__('Main currency')" for="cur" error="base_currency" :hint="__('Prices and reports use this currency. You can still accept both dollars and riel.')">
            <select id="cur" wire:model="base_currency" class="input"><option value="USD">US Dollar ($)</option><option value="KHR">Khmer Riel (៛)</option></select>
        </x-field>
        <button class="btn btn-primary btn-lg w-full" wire:loading.attr="disabled">{{ __('Create business') }}</button>
    </form>
    <form method="POST" action="{{ route('logout') }}" class="mt-4 text-center">@csrf<button class="text-sm text-muted underline underline-offset-4">{{ __('Log out') }}</button></form>
</div>
