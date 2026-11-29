<x-layouts.telegram :title="$business->displayName()">
    <div class="min-h-screen grid place-items-center px-5 text-center">
        <div class="card card-pad max-w-sm w-full space-y-3">
            @if ($business->logoUrl())
                <img src="{{ $business->logoUrl() }}" alt="" class="h-14 w-14 rounded-2xl object-cover mx-auto ring-1 ring-line">
            @else
                <x-logo :size="40" class="mx-auto" />
            @endif
            <h1 class="text-xl font-bold">{{ $business->displayName() }}</h1>
            <p class="text-[15px] text-muted">{{ __('This Telegram Mini App is not published yet. Please check back soon.') }}</p>
        </div>
    </div>
</x-layouts.telegram>
