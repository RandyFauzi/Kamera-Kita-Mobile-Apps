# Clear Glass Bottom Navigation
Komponen independen framework, tanpa dependency/CDN. Buka preview.html untuk mencoba offline. Desain mendekati referensi menggunakan CSS berlapis, bukan refraksi optik native iOS.

## Integrasi
1. Masukkan glass-nav.css dan glass-nav.js ke asset aplikasi. Salin markup component.html.
2. Tambahkan class `glass-nav--fixed` jika ingin floating di bawah layar. Sisakan padding bawah konten minimal 110px + safe area.
3. Untuk SPA, dengarkan `glassnav:change` dan arahkan tab melalui router. Sinkronkan state dari router dengan `GlassNav.setActive(document.querySelector('.glass-nav'), 'home')` atau `'profile'`. Untuk komponen yang dipasang dinamis panggil `GlassNav.init(nav)` setelah mount. Untuk navigasi server-rendered, gunakan anchor dengan href nyata menggantikan button dan set aria-current="page" dari route server.
4. Jangan menyalin demo dashboard ke aplikasi. Ganti hanya navbar. Pertahankan route, autentikasi, logo, dan konten yang ada.
5. Atur CSS custom properties `--glass-width` (320px), `--glass-height` (72px), `--glass-pad` (7px), `--glass-ink`, `--glass-muted`, `--glass-accent` sesuai kebutuhan.

## Prompt coding AI
Gunakan folder ini sebagai source of truth untuk bottom navigation. Integrasikan hanya komponen glass-nav ke aplikasi yang sudah ada, pertahankan route Beranda/Profil, dan jangan ubah halaman lainnya. Gunakan markup, CSS, dan animasi yang disediakan, sesuaikan lifecycle dengan framework. Pastikan active state mengikuti URL/router dan safe area perangkat. Uji navigasi, viewport 320–430 px, scroll, fokus keyboard, dan reduced motion. Jangan gunakan PNG sebagai tombol. Pertahankan desain pill floating, rim putih tipis berlapis, pantulan cyan lembut, shadow, serta highlight aktif yang meluncur.

## Batasan
Efek CSS meniru kilau, kedalaman, dan transparansi; tidak melakukan displacement/refraksi fisik. Hasil dipengaruhi warna konten di belakang navbar. Preview adalah simulasi dashboard, bukan aplikasi asli.
