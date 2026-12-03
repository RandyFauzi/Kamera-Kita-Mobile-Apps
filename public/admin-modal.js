(() => {
    function openModal(modal) {
        if (!modal) return;
        modal.hidden = false;
        requestAnimationFrame(() => modal.classList.add('is-open'));
        modal.querySelector('input:not([type="hidden"]), select, textarea')?.focus();
    }

    function closeModal(modal) {
        if (!modal) return;
        modal.classList.remove('is-open');
        modal.hidden = true;
    }

    function initModals() {
        document.querySelectorAll('[data-modal-open]').forEach((btn) => {
            btn.addEventListener('click', () => {
                openModal(document.getElementById(btn.dataset.modalOpen));
            });
        });

        document.querySelectorAll('.kk-modal-backdrop').forEach((modal) => {
            modal.querySelectorAll('[data-modal-close]').forEach((el) => {
                el.addEventListener('click', () => closeModal(modal));
            });
            modal.addEventListener('click', (e) => {
                if (e.target === modal) closeModal(modal);
            });
            modal.querySelectorAll('form').forEach((form) => {
                form.addEventListener('submit', () => {
                    const submitBtn = form.querySelector('button[type="submit"]');
                    if (submitBtn) {
                        submitBtn.disabled = true;
                        submitBtn.dataset.originalText = submitBtn.textContent;
                        submitBtn.textContent = 'Menyimpan...';
                    }
                });
            });
        });

        document.addEventListener('keydown', (e) => {
            if (e.key === 'Escape') {
                document.querySelectorAll('.kk-modal-backdrop.is-open').forEach(closeModal);
            }
        });
    }

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', initModals);
    } else {
        initModals();
    }
})();
