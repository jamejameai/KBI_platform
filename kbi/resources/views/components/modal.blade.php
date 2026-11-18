{{--
  Dialog bound to a Livewire boolean: <x-modal wire:model="showForm" title="…">
  Bottom sheet on phones, centred dialog from sm. Focus is trapped while open.
--}}
@props(['title' => null, 'width' => 'max-w-lg'])
<div x-data="{ open: @entangle($attributes->wire('model')) }" x-cloak
     x-on:keydown.escape.window="open = false" class="relative z-50">
    <div x-show="open" x-transition.opacity.duration.200ms class="fixed inset-0 bg-ink/30" @click="open = false" aria-hidden="true"></div>
    <div x-show="open" class="fixed inset-0 flex items-end sm:items-center justify-center sm:p-6 pointer-events-none">
        <div x-show="open" x-trap.noscroll.inert="open" role="dialog" aria-modal="true" @if ($title) aria-label="{{ $title }}" @endif
             x-transition:enter="transition ease-[var(--ease-out)] duration-[var(--duration-base)]"
             x-transition:enter-start="opacity-0 translate-y-6 sm:translate-y-2 sm:scale-[0.98]"
             x-transition:leave="transition ease-[var(--ease-in)] duration-[var(--duration-fast)]"
             x-transition:leave-end="opacity-0 translate-y-4 sm:translate-y-0 sm:scale-[0.98]"
             class="pop pointer-events-auto w-full {{ $width }} max-h-[92vh] overflow-y-auto rounded-b-none sm:rounded-[var(--radius-card)]">
            @if ($title)
                <div class="sticky top-0 bg-white flex items-center justify-between px-5 sm:px-6 pt-5 pb-3">
                    <h2 class="text-lg font-semibold">{{ $title }}</h2>
                    <button type="button" class="btn btn-ghost btn-icon btn-sm" @click="open = false" aria-label="{{ __('Close') }}">{{ icon_svg('x', 'h-4 w-4') }}</button>
                </div>
            @endif
            <div class="px-5 sm:px-6 pb-6 {{ $title ? '' : 'pt-6' }}">{{ $slot }}</div>
        </div>
    </div>
</div>
