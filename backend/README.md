# Backend KameraKita Mobile

Laravel ini adalah deployment terpisah dari website Atlas. Pada server dengan document root yang dapat diatur, layani `backend/public`. Pada Hostinger Web atau Cloud dengan document root tetap, gunakan struktur `public_html` di bawah. Pakai database, akun database, APP_KEY, dan penyimpanan privat khusus Mobile. Flutter hanya berkomunikasi melalui HTTPS di lingkungan yang diakses dari internet.

## Uji lokal

Dari direktori `backend/`, jalankan `composer install`, salin `.env.example` menjadi `.env`, lalu jalankan `php artisan key:generate`. Buat file kosong `database/database.sqlite` jika memakai SQLite. Jalankan `php artisan migrate`, lalu buat akun pilot dengan `php artisan mobile:account-create email@example.com "Nama Pilot"`. Perintah meminta kata sandi secara interaktif. Jalankan `php artisan serve`.

APK memakai kontrak `/api/mobile` yang sudah ada. Untuk uji lokal lewat USB jalankan `adb reverse tcp:8000 tcp:8000` dan gunakan APK debug yang mengarah ke `http://127.0.0.1:8000/api`. Untuk server target, build Flutter dari root repo dengan `flutter build apk --dart-define=API_BASE_URL=https://mobile.kamerakita.com/api`. Sesuaikan batas ukuran request, ukuran file, durasi request, dan disk hosting dengan MP4 asli, MP4 narasi bila ada, IMU, serta consent.

## Pemeriksaan penerimaan

- Login dan ambil profil Mobile. Identitas berasal dari database ini.
- Unggah satu klip asli, lalu revisi bernarasi untuk klip yang sama. Wajib menyertakan CSV dengan data ACCEL dan GYRO. Server memvalidasi format CSV, urutan timestamp per sensor, dan nilai sumbu.
- Jalankan `php artisan mobile:clips` dan periksa status `pending_server_review`. Pemilik juga bisa membaca status melalui `GET /api/mobile/skilled-trade/clips/{uuid}`.
- Berkas privat dapat diperiksa di `storage/app/private/clips/<id-akun>/<uuid>`. MP4 asli dan IMU berada dalam `source/`. MP4 bernarasi disimpan berdasarkan checksum. Metadata, review, dan consent berada pada revisi. Pointer ditulis setelah revisi selesai.

## Dashboard admin

Dari direktori `backend/`, setelah menyiapkan lingkungan lokal seperti di atas:

```sh
php artisan migrate
php artisan mobile:admin-create admin@example.com
php artisan mobile:clips-index
php artisan test
php artisan serve
```

Buka `http://127.0.0.1:8000/admin`. Perintah pembuatan admin meminta kata sandi secara interaktif. Peran `administrator` dapat mengelola akun kontributor, meninjau rekaman, serta mengakses media dan consent. Gunakan `--role=reviewer` untuk akses review dan artefak, atau `--role=observer` untuk akses ringkasan, metadata, dan riwayat QC. Operator CLI yang berwenang dapat membuat akun admin sesuai peran tim. Akun dan sesi admin terpisah dari token dan akun kontributor.

### Mengindeks dan meninjau rekaman

- Gunakan `php artisan mobile:clips` untuk melihat pasangan ID pemilik dan UUID yang tersimpan. Setelah mengonfirmasi identitas klip sintetis dari catatan unggahan, jalankan `php artisan mobile:clips-index --owner=ID --clip=UUID --synthetic` untuk menandainya sebagai **Data tes**. Penandaan berasal dari identifikasi eksplisit operator.
- Indeks menggunakan pasangan ID pemilik dan UUID, serta hash revisi per klip. Perintah dapat diulang tanpa menduplikasi klip, revisi, atau keputusan. Jika sinkronisasi setelah unggah gagal, periksa log aplikasi dan jalankan ulang perintah indeks. Jalankan secara berkala bila deployment memerlukan rekonsiliasi otomatis.
- Arsip privat menyimpan file, checksum, revisi, dan pointer `current.json`. Indeks membaca pointer yang sudah dipublikasikan dengan kunci arsip yang sama dengan proses unggah. Revisi yang rusak dilaporkan dan dilewati. Jika revisi aktif belum lengkap, indeks klip tersebut tidak diperbarui. IMU yang hilang, kosong, atau tidak valid mendapat status tersendiri.
- Database menyimpan indeks dan status operasional QC. Ringkasan dan antrean menggunakan keputusan terakhir untuk revisi aktif. Keputusan tersimpan dalam riwayat per revisi, bersama reviewer, alasan, dan waktu. Dashboard menampilkan waktu dalam WITA. Tanggal masuk arsip lama memakai waktu modifikasi checksum sumber, atau pointer bila checksum sumber tidak tersedia.
- Unggah dan baca status APK tetap menggunakan URL, payload, dan bentuk respons yang sama. `pending_server_review` menandai penerimaan arsip. QC manusia tersimpan terpisah di dashboard. Belum ada endpoint baru untuk Flutter. Proyek, penugasan, SOP, dan ekspor ZIP masuk tahap lanjutan.

### Persiapan staging dan deployment

1. Setelah staging disetujui dan tersedia, gunakan `staging.mobile.kamerakita.com` dan terapkan pemisahan document root sesuai jenis hosting. Gunakan database, akun, APP_KEY, cookie sesi, dan penyimpanan privat khusus staging. Jalankan uji dengan arsip sintetis di staging.
2. Pasang dependensi sesuai `composer.lock`. Gunakan HTTPS, `APP_DEBUG=false`, `SESSION_SECURE_COOKIE=true`, dan cookie sesi host-only. Siapkan batas unggah dan waktu request sesuai ukuran multipart pilot. Pastikan Laravel dapat menulis database dan penyimpanan privat. Aset dashboard Blade disajikan langsung dari `public/`.
3. Untuk rollout produksi yang disetujui, backup database dan arsip privat secara konsisten, termasuk pasangan ID pemilik dan UUID. Pertahankan APP_KEY yang digunakan oleh deployment produksi dan SQLite beserta tabel pengguna serta token yang sudah ada. Jalankan `php artisan migrate --force` dan `php artisan mobile:clips-index` pada release baru. Verifikasi satu klip pilot bertanda **Data tes**, akses admin, respons HTTP Range, privasi media/consent, dan kontrak APK lama.
4. Jika rollout harus dikembalikan, layani kode backend sebelumnya dengan database dan penyimpanan yang sama. Migrasi tahap ini menambah tabel tanpa mengubah tabel kontributor atau token. Simpan tabel baru untuk mempertahankan keputusan dan audit yang sudah masuk.

#### Hostinger dengan document root tetap

```text
domains/mobile.kamerakita.com/
├── public_html/       index.php, .htaccess, CSS, JS, dan gambar dari backend/public
└── kamerakita-app/    aplikasi Laravel, vendor, .env, SQLite dan storage privat
```

- Gunakan `public_html` sebagai direktori yang dilayani browser. Pertahankan front controller `public_html/index.php` yang memuat instalasi Laravel privat. Cocokkan jalur maintenance, `vendor/autoload.php`, dan `bootstrap/app.php` dengan direktori aplikasi privat yang aktif sebelum mengganti entry point. Salin aset publik baru bersama perubahan backend.
- Verifikasi target front controller dan lokasi database serta arsip melalui SSH sebelum mengganti release. Direktori staging dan backup tetap berada di luar document root. Pertahankan direktori yang dirujuk entry point atau proses server sampai dependensinya diketahui.
- Setelah rollout, pastikan `GET /` mengalihkan ke `/admin/login`, halaman login dan aset merespons, dan endpoint API Mobile tetap aktif. Buat akun produksi melalui `mobile:admin-create` dengan kata sandi kuat melalui prompt interaktif.
