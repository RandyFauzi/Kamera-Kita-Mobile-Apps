# Backend KameraKita Mobile

Laravel ini adalah deployment terpisah dari website Atlas. Domain target adalah `https://mobile.kamerakita.com` dengan document root `backend/public`. Pakai database, akun database, APP_KEY, dan penyimpanan privat khusus Mobile. Flutter hanya berkomunikasi melalui HTTPS di lingkungan yang diakses dari internet.

## Uji lokal

Dari direktori `backend/`, jalankan `composer install`, salin `.env.example` menjadi `.env`, lalu jalankan `php artisan key:generate`. Buat file kosong `database/database.sqlite` jika memakai SQLite. Jalankan `php artisan migrate`, lalu buat akun pilot dengan `php artisan mobile:account-create email@example.com "Nama Pilot"`. Perintah meminta kata sandi secara interaktif. Jalankan `php artisan serve`.

APK memakai kontrak `/api/mobile` yang sudah ada. Untuk uji lokal lewat USB jalankan `adb reverse tcp:8000 tcp:8000` dan gunakan APK debug yang mengarah ke `http://127.0.0.1:8000/api`. Untuk server target, build Flutter dari root repo dengan `flutter build apk --dart-define=API_BASE_URL=https://mobile.kamerakita.com/api`. Sesuaikan batas ukuran request, ukuran file, durasi request, dan disk hosting dengan MP4 asli, MP4 narasi bila ada, IMU, serta consent.

## Pemeriksaan penerimaan

- Login dan ambil profil Mobile. Identitas berasal dari database ini.
- Unggah satu klip asli, lalu revisi bernarasi untuk klip yang sama. Wajib menyertakan CSV dengan data ACCEL dan GYRO. Server memvalidasi format CSV, urutan timestamp per sensor, dan nilai sumbu.
- Jalankan `php artisan mobile:clips` dan periksa status `pending_server_review`. Pemilik juga bisa membaca status melalui `GET /api/mobile/skilled-trade/clips/{uuid}`.
- Berkas privat dapat diperiksa di `storage/app/private/clips/<id-akun>/<uuid>`. MP4 asli dan IMU berada dalam `source/`. MP4 bernarasi disimpan berdasarkan checksum. Metadata, review, dan consent berada pada revisi. Pointer ditulis setelah revisi selesai.

## Tahap dashboard

Setelah login dan unggahan diuji dari perangkat ke server, dashboard dapat menampilkan inventaris klip, pemutaran berizin, status sensor, dan review. Setelah itu tambahkan pengelolaan akun, katalog tugas dan SOP berversi, lalu QC dan ekspor batch dengan struktur 1618. Fitur pengiriman aplikasi memerlukan dashboard tersebut sebelum dapat digunakan pada deployment Mobile.

Sebelum uji eksternal, sediakan subdomain dan TLS, kredensial database khusus, backup database dan penyimpanan, serta ruang dan batas unggah yang cukup. DNS dan deployment produksi dilakukan setelah hosting tujuan ditentukan.
