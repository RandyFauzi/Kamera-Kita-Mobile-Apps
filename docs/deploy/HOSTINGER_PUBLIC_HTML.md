# Panduan Deploy & Merapikan Server Hostinger (`mobile.kamerakita.com`)

Panduan ini menyiapkan struktur `public_html/` agar berisi aplikasi Laravel (`backend/`) secara langsung seperti standar Laravel di shared hosting, sekaligus mengamankan file sensitif.

---

## 1. Cek & Backup Sisa Staging di Luar `public_html/`

Sebelum menghapus folder di luar `public_html/` (`kamerakita-stage-6d7ebc8d531612c0`, `kamerakita-stage-7e536b4c6803a8d7`, `.kamerakita-setup.lock`), pastikan tidak ada data penting di dalamnya via SSH Hostinger:

```bash
cd ~/domains/mobile.kamerakita.com
ls -la kamerakita-stage-*/storage/app/private/
ls -la kamerakita-stage-*/database/
```

Jika keduanya kosong (hanya sisa instalasi awal) dan tidak dipakai:

```bash
# Backup .env jika diperlukan, lalu hapus sisa staging
rm -rf kamerakita-stage-* .kamerakita-setup.lock
```

---

## 2. Siapkan Isi `public_html/` Khusus Web (`backend/`)

> [!IMPORTANT]
> Jangan deploy folder Flutter (`android/`, `ios/`, `lib/`, `test/`) ke `public_html/`. Hanya **isi** dari folder `backend/` yang masuk ke `public_html/`.

### Opsi A — Memakai Repo Git Terpisah untuk Web (Disarankan jika pakai Git Deploy Hostinger)
Di komputer lokal, ekstrak subfolder `backend/` menjadi repo/branch tersendiri:

```bash
git subtree split --prefix=backend -b web-only
git push <URL_REPO_WEB_BARU> web-only:main
```

Lalu di **Hostinger hPanel → Git**, arahkan deployment `mobile.kamerakita.com` ke repo web baru tersebut sehingga `public_html/` langsung berisi `app/`, `bootstrap/`, `config/`, `database/`, `public/`, `resources/`, `routes/`, `storage/`, `vendor/`, `artisan`, `.env`, dan `.htaccess`.

### Opsi B — Pindah Manual via SSH (Jika Monorepo Sudah Terlanjur di `public_html/`)
```bash
cd ~/domains/mobile.kamerakita.com/public_html

# Pindahkan isi backend ke folder sementara, bersihkan sisa Flutter, lalu kembalikan ke public_html
mv backend ../_backend_tmp
rm -rf android assets docs ios lib test .git .gitignore .metadata analysis_options.yaml "KAMERAKITA Update.md" pubspec.lock pubspec.yaml README.md
shopt -s dotglob
mv ../_backend_tmp/* .
rmdir ../_backend_tmp
```

---

## 3. Setup Laravel di `public_html/`

Jalankan perintah berikut di `~/domains/mobile.kamerakita.com/public_html`:

```bash
composer install --no-dev --optimize-autoloader
npm ci && npm run build

cp -n .env.example .env
php artisan key:generate
```

Pastikan konfigurasi `.env` untuk produksi sudah benar:

```env
APP_ENV=production
APP_DEBUG=false
APP_URL=https://mobile.kamerakita.com
```

Lalu jalankan migrasi database, cache, dan buat akun admin:

```bash
php artisan migrate --force
php artisan config:cache
php artisan route:cache
php artisan view:cache
php artisan mobile:admin-create admin@kamerakita.com --role=administrator
```

---

## 4. Verifikasi Keamanan

Karena seluruh folder Laravel berada di dalam `public_html/`, file [backend/.htaccess](file:///c:/laragon/www/kamerakita_mobile/backend/.htaccess) bertugas meneruskan request ke `public/` sekaligus memblokir akses langsung ke file sensitif. Pastikan pengecekan berikut:

1. Buka `https://mobile.kamerakita.com/admin/login` → tampil halaman login admin.
2. Buka `https://mobile.kamerakita.com/.env` → **wajib** `403 Forbidden`.
3. Buka `https://mobile.kamerakita.com/database/database.sqlite` → **wajib** `403 Forbidden`.
4. Cek endpoint API mobile: `GET https://mobile.kamerakita.com/api/mobile/skilled-trade/tasks` → mengembalikan JSON `200 OK`.
