(() => {
    function openModal(modal) {
        if (!modal) return;
        modal.hidden = false;
        requestAnimationFrame(() => modal.classList.add('is-open'));
        modal.querySelector('input:not([type="hidden"]), select, textarea, button.danger-solid, button.primary')?.focus();
    }

    function closeModal(modal) {
        if (!modal) return;
        modal.classList.remove('is-open');
        modal.hidden = true;
    }

    function initBulkSelection() {
        const checkboxes = Array.from(document.querySelectorAll('input[type="checkbox"][name="clip_ids[]"]'));
        const selectAll = document.querySelector('input[type="checkbox"][data-select-all="clip_ids[]"]');
        const countBadges = document.querySelectorAll('[data-selected-count]');
        const confirmCounts = document.querySelectorAll('[data-confirm-count]');
        const selectionButtons = document.querySelectorAll('[data-requires-selection]');

        if (!checkboxes.length) return;

        function sync() {
            const checked = checkboxes.filter((cb) => cb.checked).length;
            countBadges.forEach((el) => {
                el.textContent = `${checked} dipilih`;
                el.classList.toggle('has-selection', checked > 0);
            });
            confirmCounts.forEach((el) => {
                el.textContent = String(checked);
            });
            selectionButtons.forEach((btn) => {
                btn.disabled = checked === 0;
            });
            if (selectAll) {
                selectAll.checked = checked > 0 && checked === checkboxes.length;
                selectAll.indeterminate = checked > 0 && checked < checkboxes.length;
            }
        }

        if (selectAll) {
            selectAll.addEventListener('change', () => {
                checkboxes.forEach((cb) => {
                    cb.checked = selectAll.checked;
                });
                sync();
            });
        }

        checkboxes.forEach((cb) => cb.addEventListener('change', sync));
        sync();
    }

    function initModals() {
        document.querySelectorAll('[data-modal-open]').forEach((btn) => {
            btn.addEventListener('click', () => {
                if (btn.disabled) return;
                openModal(document.getElementById(btn.dataset.modalOpen));
            });
        });

        document.querySelectorAll('[data-submit-form]').forEach((btn) => {
            btn.addEventListener('click', () => {
                const form = document.getElementById(btn.dataset.submitForm);
                if (!form) return;
                if (btn.dataset.formAction) {
                    form.action = btn.dataset.formAction;
                }
                form.noValidate = true;
                btn.disabled = true;
                btn.textContent = 'Menghapus...';
                form.submit();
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
                        submitBtn.textContent = submitBtn.dataset.loadingText || 'Menyimpan...';
                    }
                });
            });
        });

        document.addEventListener('keydown', (e) => {
            if (e.key === 'Escape') {
                document.querySelectorAll('.kk-modal-backdrop.is-open').forEach(closeModal);
            }
        });

        initBulkSelection();
    }

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', initModals);
    } else {
        initModals();
    }
})();
