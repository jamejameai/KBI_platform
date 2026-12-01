{{--
  Log-in / sign-up pop-up for public site pages (guests only). Any link to /login or /register on the page opens it
  instead of leaving the page (see resources/js/auth/modal.js); modifier-clicks and new tabs still go to the full pages.
  Bottom sheet on phones, centred dialog from sm.
--}}
<div x-data="kbiAuthModal({ login: @js(route('login', [], false)), register: @js(route('register', [], false)) })"
     data-auth-modal class="relative z-50" x-on:keydown.escape.window="isOpen && close()">
    <div x-show="isOpen" x-cloak class="auth-backdrop" @click="close()" aria-hidden="true"
         x-transition:enter="transition-opacity duration-[var(--duration-slow)] ease-[var(--ease-out)] motion-reduce:transition-none"
         x-transition:enter-start="opacity-0"
         x-transition:leave="transition-opacity duration-[var(--duration-base)] ease-[var(--ease-in)] motion-reduce:transition-none"
         x-transition:leave-end="opacity-0"></div>

    <div x-show="isOpen" x-cloak class="auth-modal-wrap">
        <div x-show="isOpen" x-trap.noscroll.inert="isOpen" role="dialog" aria-modal="true" :aria-labelledby="view + '-title'" class="auth-modal"
             x-transition:enter="auth-modal-enter" x-transition:enter-start="auth-modal-from" x-transition:enter-end="auth-modal-to"
             x-transition:leave="auth-modal-leave" x-transition:leave-start="auth-modal-to" x-transition:leave-end="auth-modal-from">
            <div class="auth-views">
                <div class="auth-view" x-show="view === 'login'"
                     x-transition:enter="auth-view-enter" x-transition:enter-start="auth-view-from" x-transition:enter-end="auth-view-to"
                     x-transition:leave="auth-view-leave" x-transition:leave-start="auth-view-to" x-transition:leave-end="auth-view-out">
                    <livewire:identity.login :modal="true" />
                </div>
                <div class="auth-view" x-show="view === 'register'" x-cloak
                     x-transition:enter="auth-view-enter" x-transition:enter-start="auth-view-from" x-transition:enter-end="auth-view-to"
                     x-transition:leave="auth-view-leave" x-transition:leave-start="auth-view-to" x-transition:leave-end="auth-view-out">
                    <livewire:identity.register :modal="true" />
                </div>
            </div>
            <button type="button" class="auth-close" @click="close()" aria-label="{{ __('Close') }}">{{ icon_svg('x', 'h-4 w-4') }}</button>
        </div>
    </div>
</div>
