const passwordToggle = document.querySelector('[data-password-toggle]');
const passwordField = document.getElementById('password');

if (passwordToggle && passwordField) {
    passwordToggle.hidden = false;
    passwordToggle.addEventListener('click', () => {
        const show = passwordField.type === 'password';
        passwordField.type = show ? 'text' : 'password';
        passwordToggle.textContent = show ? 'Sembunyikan' : 'Lihat';
        passwordToggle.setAttribute('aria-pressed', String(show));
    });
}
