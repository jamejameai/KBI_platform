/*
 * Log-in / sign-up pop-up on public site pages (views/components/auth/modal.blade.php).
 * Clicks on any /login or /register link are caught (capture phase) and open the pop-up on the right view;
 * sign-up links pass their ?type= and ?plan= to the Register component. The full pages stay as the fallback.
 */
import { authLinkTarget } from './links.js';

document.addEventListener('alpine:init', () => {
    window.Alpine.data('kbiAuthModal', (paths) => {
        let onClick = () => {};
        return {
            isOpen: false,
            view: 'login',

            init() {
                onClick = (event) => {
                    const a = event.target instanceof Element ? event.target.closest('a[href]') : null;
                    const target = authLinkTarget(event, a && {
                        href: a.getAttribute('href'),
                        target: a.getAttribute('target') ?? '',
                        download: a.hasAttribute('download'),
                        optOut: a.dataset.authModal === 'off',
                    }, window.location.href, paths);
                    if (!target) return;
                    event.preventDefault();
                    this.open(target.view, target);
                };
                document.addEventListener('click', onClick, true);
            },

            destroy() {
                document.removeEventListener('click', onClick, true);
            },

            /** @param {'login'|'register'} view */
            open(view, { type = null, plan = null } = {}) {
                if (view === 'register') {
                    window.Livewire?.dispatch('auth-prefill', { type, plan });
                }
                this.view = view;
                if (!this.isOpen) {
                    window.dispatchEvent(new CustomEvent('kbi-auth-open'));
                    this.isOpen = true;
                }
            },

            close() {
                this.isOpen = false;
            },
        };
    });
});

/* After a failed submit on a log-in / sign-up card (pop-up or full page), move focus to the first field with an error. */
document.addEventListener('livewire:init', () => {
    window.Livewire.hook('commit', ({ component, succeed }) => {
        if (!component.el?.classList?.contains('auth-card')) return;
        succeed(() => requestAnimationFrame(() => {
            const invalid = component.el.querySelector('[aria-invalid="true"]');
            if (invalid && invalid.offsetParent && document.activeElement !== invalid) invalid.focus({ preventScroll: false });
        }));
    });
});
