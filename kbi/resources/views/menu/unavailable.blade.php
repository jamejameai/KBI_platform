<x-layouts.menu :title="$business->name">
    <div class="min-h-screen grid place-items-center px-6 text-center">
        <div>
            <h1 class="text-2xl font-bold">{{ $business->displayName() }}</h1>
            <p class="mt-2 text-muted">{{ __('This menu is not available yet. Please ask our staff.') }}</p>
        </div>
    </div>
</x-layouts.menu>
