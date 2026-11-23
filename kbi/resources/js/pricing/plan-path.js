/*
 * Home pricing growth path (views/site/partials/plan-path.blade.php). Normal page scroll moves a line from
 * plan to plan; each plan lights up as the line reaches it and its price counts up once. Desktop: a
 * horizontal road; phones: a vertical one. Listens to scroll only while the path is near the screen.
 * Reduced motion: everything shows complete at once.
 */
import { roadState, formatPrice, COUNT_MS } from './motion.js';

const prefersReducedMotion = () => window.matchMedia('(prefers-reduced-motion: reduce)').matches;
const easeOut = (x) => 1 - (1 - x) ** 3;

document.addEventListener('alpine:init', () => {
    window.Alpine.data('kbiPlanPath', () => {
        let cleanup = () => {};
        return {
            init() { cleanup = mountPlanPath(this.$el); },
            destroy() { cleanup(); },
        };
    });
});

function mountPlanPath(root) {
    const stops = [...root.querySelectorAll('.path-stop')];
    const dots = stops.map((s) => s.querySelector('.path-dot'));
    const amounts = stops.map((s) => s.querySelector('.path-amount'));
    const counted = stops.map(() => false);
    const vertical = window.matchMedia('(max-width: 767px)');
    let frame = 0, listening = false;

    const showAll = () => stops.forEach((s, i) => {
        s.classList.add('is-reached');
        s.style.setProperty('--seg', i < stops.length - 1 ? '1' : '0');
    });
    if (prefersReducedMotion() || !stops.length) {
        showAll();
        return () => {};
    }
    root.classList.add('is-live');

    function countUp(i) {
        const el = amounts[i];
        const target = parseFloat(el.dataset.price || '0');
        counted[i] = true;
        if (!(target > 0)) return;
        const template = el.textContent.trim();
        const start = performance.now();
        const step = (now) => {
            const t = Math.min(1, (now - start) / COUNT_MS);
            el.textContent = formatPrice(template, target * easeOut(t));
            if (t < 1) requestAnimationFrame(step);
            else el.textContent = template;
        };
        el.textContent = formatPrice(template, 0);
        requestAnimationFrame(step);
    }

    function update() {
        frame = 0;
        const { reached, seg } = roadState({
            vertical: vertical.matches,
            vh: window.innerHeight,
            roadTop: dots[0].getBoundingClientRect().top,
            dotTops: dots.map((d) => d.getBoundingClientRect().top),
            count: stops.length,
        });
        stops.forEach((s, i) => {
            s.classList.toggle('is-reached', reached[i]);
            s.style.setProperty('--seg', seg[i].toFixed(3));
            if (reached[i] && !counted[i]) countUp(i);
        });
    }
    const request = () => { if (!frame) frame = requestAnimationFrame(update); };

    const observer = new IntersectionObserver(([entry]) => {
        if (entry.isIntersecting && !listening) {
            listening = true;
            window.addEventListener('scroll', request, { passive: true });
            window.addEventListener('resize', request);
            request();
        } else if (!entry.isIntersecting && listening) {
            listening = false;
            window.removeEventListener('scroll', request);
            window.removeEventListener('resize', request);
        }
    }, { rootMargin: '25% 0px 25% 0px' });
    observer.observe(root);

    return () => {
        observer.disconnect();
        cancelAnimationFrame(frame);
        window.removeEventListener('scroll', request);
        window.removeEventListener('resize', request);
    };
}
