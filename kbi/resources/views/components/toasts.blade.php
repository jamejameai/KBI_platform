{{-- Global toast stack. role=status keeps announcements polite. --}}
<div x-data class="fixed z-[60] inset-x-0 bottom-4 sm:bottom-auto sm:top-4 sm:right-4 sm:left-auto flex flex-col items-center sm:items-end gap-2 px-4 pointer-events-none no-print"
     role="status" aria-live="polite" aria-atomic="false">
    @if (session('toast'))
        <span x-init="$nextTick(() => $store.toasts.push(@js(session('toast'))))"></span>
    @endif
    <template x-for="t in $store.toasts.items" :key="t.id">
        <div x-transition:enter="transition ease-[var(--ease-out)] duration-[var(--duration-base)]"
             x-transition:enter-start="opacity-0 translate-y-2 scale-[0.98]"
             x-transition:leave="transition ease-[var(--ease-in)] duration-[var(--duration-fast)]"
             x-transition:leave-end="opacity-0"
             class="pop pointer-events-auto flex items-center gap-3 pl-3.5 pr-2 py-2.5 max-w-sm w-full sm:w-auto">
            <span class="dot shrink-0" :class="t.type === 'error' ? 'bg-negative' : 'bg-positive'"></span>
            <p class="text-sm font-medium text-ink" x-text="t.message"></p>
            <button type="button" class="btn btn-ghost btn-sm btn-icon !h-7 !w-7 ml-auto" @click="$store.toasts.dismiss(t.id)" aria-label="{{ __('Dismiss') }}">
                {{ icon_svg('x', 'h-4 w-4') }}
            </button>
        </div>
    </template>
</div>
