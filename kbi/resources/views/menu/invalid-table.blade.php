<x-layouts.menu :title="$business->name">
    <div class="min-h-screen grid place-items-center px-6 text-center">
        <div>
            <h1 class="text-2xl font-bold">{{ $business->displayName() }}</h1>
            <p class="mt-2 text-muted">{{ __('This table QR code is no longer valid. Please ask our staff for help.') }}</p>
            @if ($business->menu_published)<a href="{{ route('menu.show', $business->slug) }}" class="btn btn-secondary mt-6">{{ __('View menu') }}</a>@endif
        </div>
    </div>
</x-layouts.menu>
