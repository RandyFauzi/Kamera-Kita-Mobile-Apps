const passwordToggle = document.querySelector('[data-password-toggle]');
const passwordField = document.getElementById('password');
const loginForm = document.querySelector('.login-form');
const submitBtn = document.querySelector('[data-login-submit]');

if (passwordToggle && passwordField) {
    passwordToggle.hidden = false;
    const iconShow = passwordToggle.querySelector('.icon-show');
    const iconHide = passwordToggle.querySelector('.icon-hide');

    passwordToggle.addEventListener('click', () => {
        const show = passwordField.type === 'password';
        passwordField.type = show ? 'text' : 'password';
        passwordToggle.setAttribute('aria-pressed', String(show));
        passwordToggle.setAttribute('aria-label', show ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi');
        if (iconShow && iconHide) {
            iconShow.style.display = show ? 'none' : '';
            iconHide.style.display = show ? '' : 'none';
        }
    });
}

if (loginForm && submitBtn) {
    loginForm.addEventListener('submit', () => {
        const label = submitBtn.querySelector('span');
        submitBtn.disabled = true;
        if (label) {
            label.textContent = 'Memproses...';
        }
    });
}
