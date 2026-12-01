/*
 * Owner portal sidebar: scalable width (drag or keyboard), click-to-close/open on desktop,
 * and persistent state across Livewire navigations without layout flash.
 */
export const DEFAULT_SIDEBAR_WIDTH = 264;
export const MIN_SIDEBAR_WIDTH = 208;
export const MAX_SIDEBAR_WIDTH = 340;
export const SIDEBAR_STEP = 16;
export const STORAGE_WIDTH_KEY = 'kbi.sidebar.width';
export const STORAGE_OPEN_KEY = 'kbi.sidebar.open';

/** Clamps any candidate width into the usable desktop range; invalid values return the default. */
export function clampSidebarWidth(value) {
    if (value === null || value === undefined || value === '') return DEFAULT_SIDEBAR_WIDTH;
    const n = Number(value);
    if (!Number.isFinite(n) || n <= 0) return DEFAULT_SIDEBAR_WIDTH;
    return Math.round(Math.min(MAX_SIDEBAR_WIDTH, Math.max(MIN_SIDEBAR_WIDTH, n)));
}

/** Parses stored open flag; defaults to true when absent or unreadable. */
export function parseSidebarOpen(value) {
    if (value === false || value === 'false' || value === '0' || value === 0) return false;
    return true;
}

/** Keyboard alternative for resizing the sidebar separator (WCAG 2.2 AA). */
export function nextSidebarWidthForKey(key, current) {
    const base = clampSidebarWidth(current);
    switch (key) {
        case 'ArrowRight':
            return clampSidebarWidth(base + SIDEBAR_STEP);
        case 'ArrowLeft':
            return clampSidebarWidth(base - SIDEBAR_STEP);
        case 'Home':
            return MIN_SIDEBAR_WIDTH;
        case 'End':
            return MAX_SIDEBAR_WIDTH;
        case 'Enter':
        case ' ':
        case '0':
            return DEFAULT_SIDEBAR_WIDTH;
        default:
            return null;
    }
}

function safeGet(key) {
    try {
        return window.localStorage.getItem(key);
    } catch {
        return null;
    }
}

function safeSet(key, value) {
    try {
        window.localStorage.setItem(key, String(value));
    } catch {
        // Storage may be unavailable in private browsing modes.
    }
}

function applyRootState(width, open) {
    const root = document.documentElement;
    root.style.setProperty('--sidebar-w', `${clampSidebarWidth(width)}px`);
    root.dataset.sidebar = open ? 'open' : 'closed';
}

function isEditableTarget(target) {
    if (!target || !(target instanceof Element)) return false;
    if (target.isContentEditable) return true;
    return ['INPUT', 'TEXTAREA', 'SELECT'].includes(target.tagName);
}

if (typeof document !== 'undefined') {
    document.addEventListener('alpine:init', () => {
        const Alpine = window.Alpine;
        if (!Alpine) return;

        Alpine.data('kbiPortalSidebar', () => ({
            nav: false,
            desktopOpen: true,
            width: DEFAULT_SIDEBAR_WIDTH,
            resizing: false,
            _cleanup: null,

            init() {
                this.width = clampSidebarWidth(safeGet(STORAGE_WIDTH_KEY));
                this.desktopOpen = parseSidebarOpen(safeGet(STORAGE_OPEN_KEY));
                applyRootState(this.width, this.desktopOpen);

                const onKeydown = (e) => {
                    if ((e.metaKey || e.ctrlKey) && !e.shiftKey && !e.altKey && e.key.toLowerCase() === 'b') {
                        if (isEditableTarget(e.target)) return;
                        if (window.matchMedia('(min-width: 1024px)').matches) {
                            e.preventDefault();
                            this.toggleDesktop();
                        }
                    } else if (e.key === 'Escape' && this.nav) {
                        this.nav = false;
                    }
                };

                const onNavigated = () => {
                    this.nav = false;
                    applyRootState(this.width, this.desktopOpen);
                };

                const mq = window.matchMedia('(min-width: 1024px)');
                const onMedia = (e) => {
                    if (e.matches) this.nav = false;
                };

                window.addEventListener('keydown', onKeydown);
                document.addEventListener('livewire:navigated', onNavigated);
                mq.addEventListener('change', onMedia);

                this._cleanup = () => {
                    window.removeEventListener('keydown', onKeydown);
                    document.removeEventListener('livewire:navigated', onNavigated);
                    mq.removeEventListener('change', onMedia);
                };
            },

            destroy() {
                this._cleanup?.();
            },

            toggleDesktop() {
                this.desktopOpen = !this.desktopOpen;
                safeSet(STORAGE_OPEN_KEY, this.desktopOpen ? '1' : '0');
                applyRootState(this.width, this.desktopOpen);
            },

            openDesktop() {
                if (this.desktopOpen) return;
                this.desktopOpen = true;
                safeSet(STORAGE_OPEN_KEY, '1');
                applyRootState(this.width, true);
            },

            closeDesktop() {
                if (!this.desktopOpen) return;
                this.desktopOpen = false;
                safeSet(STORAGE_OPEN_KEY, '0');
                applyRootState(this.width, false);
            },

            setWidth(next) {
                this.width = clampSidebarWidth(next);
                applyRootState(this.width, this.desktopOpen);
                safeSet(STORAGE_WIDTH_KEY, this.width);
            },

            resetWidth() {
                this.setWidth(DEFAULT_SIDEBAR_WIDTH);
            },

            startResize(event) {
                if (event.pointerType === 'mouse' && event.button !== 0) return;
                if (!window.matchMedia('(min-width: 1024px)').matches) return;
                event.preventDefault();

                const startX = event.clientX;
                const startWidth = this.width;
                let pending = null;
                let raf = 0;

                this.resizing = true;
                document.documentElement.dataset.sidebarResizing = 'true';

                const flush = () => {
                    raf = 0;
                    if (pending === null) return;
                    this.width = pending;
                    document.documentElement.style.setProperty('--sidebar-w', `${this.width}px`);
                    pending = null;
                };

                const onMove = (e) => {
                    pending = clampSidebarWidth(startWidth + (e.clientX - startX));
                    if (!raf) raf = requestAnimationFrame(flush);
                };

                const finish = () => {
                    if (raf) cancelAnimationFrame(raf);
                    flush();
                    this.resizing = false;
                    delete document.documentElement.dataset.sidebarResizing;
                    safeSet(STORAGE_WIDTH_KEY, this.width);
                    window.removeEventListener('pointermove', onMove);
                    window.removeEventListener('pointerup', finish);
                    window.removeEventListener('pointercancel', finish);
                };

                window.addEventListener('pointermove', onMove);
                window.addEventListener('pointerup', finish);
                window.addEventListener('pointercancel', finish);
            },

            onHandleKeydown(event) {
                const next = nextSidebarWidthForKey(event.key, this.width);
                if (next === null) return;
                event.preventDefault();
                this.setWidth(next);
            },
        }));
    });
}
