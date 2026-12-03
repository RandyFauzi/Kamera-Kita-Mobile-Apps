(() => {
    const reduced = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (reduced) return;

    function revealCards() {
        const cards = document.querySelectorAll('.kk-dashboard > *, .kk-hero-grid > *, .kk-stats-grid > *, .kk-analytics-grid > *, .kk-domain-grid > *, .review-grid > *, .support-grid > *');
        cards.forEach((el, idx) => {
            el.classList.add('kk-reveal');
            el.style.transitionDelay = `${Math.min(idx * 35, 240)}ms`;
            requestAnimationFrame(() => {
                requestAnimationFrame(() => el.classList.add('is-visible'));
            });
        });
    }

    function animateBars() {
        document.querySelectorAll('.kk-bar-fill').forEach((bar) => {
            const target = bar.style.width;
            if (!target) return;
            bar.style.width = '0%';
            requestAnimationFrame(() => {
                requestAnimationFrame(() => {
                    bar.style.transition = 'width 520ms cubic-bezier(0.22, 1, 0.36, 1)';
                    bar.style.width = target;
                });
            });
        });

        document.querySelectorAll('.kk-chart-bar').forEach((bar, idx) => {
            const target = bar.style.height;
            if (!target) return;
            bar.style.height = '0%';
            setTimeout(() => {
                bar.style.transition = 'height 460ms cubic-bezier(0.22, 1, 0.36, 1)';
                bar.style.height = target;
            }, 60 + idx * 35);
        });
    }

    function animateCounters() {
        document.querySelectorAll('[data-count-to]').forEach((el) => {
            const target = parseInt(el.dataset.countTo || '0', 10);
            if (!Number.isFinite(target) || target <= 0) return;
            const suffix = el.dataset.countSuffix || '';
            const duration = 420;
            const start = performance.now();

            function tick(now) {
                const progress = Math.min(1, (now - start) / duration);
                const eased = 1 - Math.pow(1 - progress, 3);
                const current = Math.round(target * eased);
                el.textContent = current.toLocaleString('id-ID') + suffix;
                if (progress < 1) requestAnimationFrame(tick);
            }
            requestAnimationFrame(tick);
        });
    }

    function init() {
        revealCards();
        animateBars();
        animateCounters();
    }

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', init);
    } else {
        init();
    }
})();
