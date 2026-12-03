(() => {
    const CHEVRON_SVG = '<svg class="kk-chevron" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 9l6 6 6-6"/></svg>';
    const CHECK_SVG = '<svg class="kk-option-check" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M20 6L9 17l-5-5"/></svg>';

    let activeClose = null;

    function closeActive() {
        if (typeof activeClose === 'function') {
            activeClose();
            activeClose = null;
        }
    }

    function positionPopover(trigger, popover) {
        const rect = trigger.getBoundingClientRect();
        const width = Math.max(rect.width, 200);
        popover.style.width = `${width}px`;
        popover.style.left = `${Math.min(Math.max(8, rect.left), window.innerWidth - width - 8)}px`;

        const popHeight = popover.offsetHeight || 240;
        const spaceBelow = window.innerHeight - rect.bottom - 12;
        const top = spaceBelow >= Math.min(popHeight, 180) || rect.top < popHeight
            ? rect.bottom + 6
            : Math.max(8, rect.top - popHeight - 6);
        popover.style.top = `${top}px`;
    }

    function enhanceSelect(select) {
        if (!select || select.dataset.kkEnhanced === '1' || select.hasAttribute('data-native-select') || select.multiple) {
            return;
        }
        select.dataset.kkEnhanced = '1';

        const host = document.createElement('div');
        host.className = 'kk-control-host';
        if (select.style.width) {
            host.style.width = select.style.width;
        }
        select.parentNode.insertBefore(host, select);
        host.appendChild(select);
        select.classList.add('kk-native-hidden');
        select.tabIndex = -1;

        const trigger = document.createElement('button');
        trigger.type = 'button';
        trigger.className = 'kk-select-trigger';
        if (select.closest('.bulk-bar')) {
            trigger.classList.add('is-compact');
        }
        trigger.setAttribute('aria-haspopup', 'listbox');
        trigger.setAttribute('aria-expanded', 'false');
        if (select.getAttribute('aria-label')) {
            trigger.setAttribute('aria-label', select.getAttribute('aria-label'));
        }
        trigger.disabled = select.disabled;

        const labelSpan = document.createElement('span');
        labelSpan.className = 'kk-trigger-label';
        trigger.appendChild(labelSpan);
        trigger.insertAdjacentHTML('beforeend', CHEVRON_SVG);
        host.appendChild(trigger);

        function syncTrigger() {
            const opt = select.options[select.selectedIndex];
            labelSpan.textContent = opt ? opt.textContent.trim() : '';
            trigger.classList.toggle('is-placeholder', !opt || opt.value === '');
            trigger.disabled = select.disabled;
        }

        syncTrigger();
        select.addEventListener('change', syncTrigger);

        trigger.addEventListener('click', (event) => {
            event.stopPropagation();
            if (trigger.classList.contains('is-open')) {
                closeActive();
                return;
            }
            closeActive();

            const popover = document.createElement('div');
            popover.className = 'kk-popover';
            popover.setAttribute('role', 'listbox');

            const options = Array.from(select.options);
            let searchInput = null;
            if (options.length >= 6) {
                const wrap = document.createElement('div');
                wrap.className = 'kk-popover-search-wrap';
                searchInput = document.createElement('input');
                searchInput.type = 'search';
                searchInput.className = 'kk-popover-search';
                searchInput.placeholder = 'Cari pilihan...';
                wrap.appendChild(searchInput);
                popover.appendChild(wrap);
            }

            const list = document.createElement('div');
            list.className = 'kk-select-list';
            popover.appendChild(list);

            function renderOptions(query = '') {
                const q = query.trim().toLowerCase();
                list.innerHTML = '';
                const matched = options.filter((opt) => !q || opt.textContent.toLowerCase().includes(q));
                if (matched.length === 0) {
                    const empty = document.createElement('div');
                    empty.className = 'kk-popover-empty';
                    empty.textContent = 'Tidak ada pilihan cocok';
                    list.appendChild(empty);
                    return;
                }
                for (const opt of matched) {
                    const btn = document.createElement('button');
                    btn.type = 'button';
                    btn.className = 'kk-select-option';
                    btn.setAttribute('role', 'option');
                    const isSelected = opt.value === select.value;
                    if (isSelected) {
                        btn.classList.add('is-selected');
                        btn.setAttribute('aria-selected', 'true');
                    }
                    btn.disabled = opt.disabled;

                    const text = document.createElement('span');
                    text.className = 'kk-option-text';
                    text.textContent = opt.textContent.trim();
                    btn.appendChild(text);
                    if (isSelected) {
                        btn.insertAdjacentHTML('beforeend', CHECK_SVG);
                    }
                    btn.addEventListener('click', () => {
                        select.value = opt.value;
                        select.dispatchEvent(new Event('change', { bubbles: true }));
                        closeActive();
                        trigger.focus();
                    });
                    list.appendChild(btn);
                }
            }

            renderOptions();
            document.body.appendChild(popover);
            positionPopover(trigger, popover);

            requestAnimationFrame(() => {
                trigger.classList.add('is-open');
                trigger.setAttribute('aria-expanded', 'true');
                popover.classList.add('is-open');
                if (searchInput) {
                    searchInput.focus();
                }
            });

            if (searchInput) {
                searchInput.addEventListener('input', () => {
                    renderOptions(searchInput.value);
                    positionPopover(trigger, popover);
                });
            }

            const onDocClick = (e) => {
                if (!popover.contains(e.target) && !host.contains(e.target)) {
                    closeActive();
                }
            };
            const onKeyDown = (e) => {
                if (e.key === 'Escape') {
                    closeActive();
                    trigger.focus();
                }
            };
            const onRelayout = () => closeActive();

            document.addEventListener('click', onDocClick);
            document.addEventListener('keydown', onKeyDown);
            window.addEventListener('resize', onRelayout);
            window.addEventListener('scroll', onRelayout, true);

            activeClose = () => {
                trigger.classList.remove('is-open');
                trigger.setAttribute('aria-expanded', 'false');
                popover.remove();
                document.removeEventListener('click', onDocClick);
                document.removeEventListener('keydown', onKeyDown);
                window.removeEventListener('resize', onRelayout);
                window.removeEventListener('scroll', onRelayout, true);
            };
        });
    }

    function enhanceAll(root = document) {
        root.querySelectorAll('select').forEach(enhanceSelect);
    }

    window.KameraKitaSelect = { enhance: enhanceAll, enhanceOne: enhanceSelect };

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', () => enhanceAll());
    } else {
        enhanceAll();
    }
})();
