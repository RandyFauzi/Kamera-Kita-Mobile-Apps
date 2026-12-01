# Arsip klip 1618

Operator memilih aktivitas sebelum merekam. Setelah Stop, buka Riwayat, putar klip, lalu ketuk ikon pemeriksaan. Detail menampilkan dimensi setelah rotasi, codec, durasi track/file, jumlah frame dan FPS dari timestamp presentasi. Klip lama yang sudah tercatat di Riwayat bisa dilengkapi di sini.

Pemeriksaan cadence lokal menggunakan semua interval timestamp setelah diurutkan. Toleransi internal pilot adalah 1 ms per interval dan selisih rata-rata kurang dari 0,15 FPS dari 30 atau 60. Angka toleransi tersebut merupakan keputusan implementasi. Pemeriksaan manusia mencakup framing, sudut pandang, kelengkapan, privasi dan kecukupan consent. Rasio durasi batch dan aturan narasi berlaku saat menyiapkan kiriman.

## Penempatan server

Endpoint Laravel `POST /api/mobile/skilled-trade/clips` memakai Sanctum dan partner aktif. Dari Detail rekaman pilih **Simpan versi ke arsip server**. Login memakai akun mitra. Aplikasi menyimpan token di memori sampai proses ditutup. Arsip menerima klip untuk pemeriksaan internal, termasuk klip dengan masalah yang diketahui.

```text
storage/app/private/collections/1618/skilled-trade/partners/<partner-id>/clips/<clip-id>/
  source/
    video.mp4
    imu.csv
    manifest.json
    hashes.json
  revisions/<revision-sha256>/
    metadata.json
    inspection.json
    review.json
    consent/<file-sha256>.<ext>
  current.json
```

ID klip berasal dari sesi Android dan dipakai kembali pada retry. Server menentukan ID mitra dari sesi login. Hash sumber diperiksa saat retry. Jika isi sumber berbeda untuk ID yang sama, server mengembalikan 409. Penulisan satu klip memakai lock filesystem, staging di volume yang sama dan penggantian pointer setelah revisi lengkap. Folder consent hanya berisi lampiran yang menyertai revisi. Backup harus mencakup source, revisions dan current.json secara konsisten. Struktur ini untuk satu filesystem privat yang mendukung flock dan rename atomik.

## Operasional

- Build Android untuk server tujuan dengan `flutter build apk --dart-define=API_BASE_URL=https://domain-anda/api`. Default debug memakai loopback perangkat dan port 8000. Untuk backend lokal lewat USB jalankan `adb reverse tcp:8000 tcp:8000`.
- Selaraskan batas body reverse proxy, PHP post_max_size, upload_max_filesize, batas waktu dan ruang disk dengan ukuran MP4 sampai 20 menit berikut lampirannya. Request memakai multipart. Retry mengirim ulang media, tetapi arsip hanya menyimpan satu salinan sumber.
- Pada proyek Laravel jalankan `php artisan skilled-trade:inventory`. Filter opsional misalnya `--country=Indonesia` atau `--category="Repairs and DIY"`. Daftar menunjukkan klip, mitra, tugas, durasi, QC lokal dan revisi aktif.
- Untuk rancangan ekspor selanjutnya, bekukan pasangan clip_id dan revision dalam daftar batch. Pilih hanya klip yang disetujui reviewer server. Ambil video sumber, metadata dari revisi yang dipilih serta consent yang relevan. Peta field ke template resmi 1618 saat tersedia. Simpan daftar batch terpisah agar revisi berikutnya tidak mengubah kiriman lama. Status pending_server_review dan hasil pemeriksaan perangkat bukan persetujuan klien.



## Versi bernarasi

Pada detail Riwayat, impor MP4 final dengan suara narator manusia yang direkam sesudah tindakan. Android menyalin berkas, memeriksa kontainer dan keberadaan trek audio, lalu menyimpan versi baru di direktori narasi klip. Pilihan versi, hasil inspeksi dan pemeriksaan manual disimpan lokal per versi. Pembatalan atau berkas yang ditolak tidak mengganti versi aktif.

Reviewer memutar hasil impor untuk membandingkan gambar, memeriksa Say-After-Act, suara manusia dan pembisuan audio asli. Reviewer memasukkan jumlah kata total, jumlah kata langkah/suasana, serta jeda tanpa ucapan terpanjang. Aplikasi menghitung ambang QC menggunakan durasi MP4 yang dipilih.

Saat versi bernarasi diarsipkan, endpoint POST /api/mobile/skilled-trade/clips/narrated menerima MP4 final dan sumber asli. Server menyimpan MP4 final di narrations/<sha256>.mp4. File media.json di dalam revisi menentukan video yang dipakai saat pengiriman. Ekspor mendatang harus membaca referensi ini untuk metadata narrated=true. Revisi tanpa narasi memakai source/video.mp4.


## Ekspor pilot

Admin dan superadmin membuka **Batch pilot 1618** di portal, atau melalui tab Uploads aplikasi Android. Portal memakai sesi login web. Tiap revisi menyimpan pemeriksaan dan persetujuan sendiri. Admin dapat memutar MP4 dan membuka consent sebelum menyetujui revisi yang lolos QC lokal. Setelah itu, pilih satu revisi per klip. Jumlah sampel harus 3–5, rata-rata 5–10 menit dan minimal satu klip bernarasi. Validasi server juga memeriksa durasi per klip, spesifikasi video dan review terkait. Persetujuan melekat pada revisi dan bukti yang diperiksa.

Pada ekspor, server memverifikasi SHA-256 MP4 dan setiap consent. ZIP berisi satu folder per UUID klip, berisi MP4 versi terpilih, JSON sepuluh field metadata, serta subfolder consent bila ada. Batch selesai disimpan privat di batches/<batch-id>/pilot.zip dengan selection.json sebagai catatan internal berisi daftar revisi, operator, durasi dan waktu. Mengunduh ulang batch memakai ZIP yang sama. Ekspor memakai ekstensi PHP zip dan memerlukan ruang kosong untuk seluruh paket. Untuk klip besar sesuaikan timeout PHP/proxy dengan waktu membaca dan menghitung hash serta menulis ZIP.

## IMU di alur operator dan paket pilot

Build Android ini memprioritaskan pengumpulan IMU. Sebelum sesi dimulai, perangkat harus memiliki akselerometer dan giroskop, dan Android harus berhasil mendaftarkan kedua listener. Saat merekam, indikator menunjukkan jumlah sampel per kanal dan memperingatkan saat salah satu kanal belum memperbarui sampel selama dua detik. Stop tetap tersedia.

Riwayat membaca CSV dari disk. Ekspor baru memeriksa header, timestamp yang meningkat untuk tiap kanal, nilai tiga sumbu yang berhingga, keberadaan sampel ACCEL dan GYRO serta checksum arsip. ZIP menyertakan <clip-id>/imu.csv bersama video, metadata dan consent yang berlaku. Timestamp memakai jam sensor Android dalam nanodetik, ACCEL dalam m/s² dan GYRO dalam rad/s. Untuk video bernarasi, CSV berasal dari pengambilan asli. Operator harus mempertahankan garis waktu gambar ketika mengganti audio. Brief 1618 mengutamakan IMU pada perangkat yang mendukungnya; kedua kanal merupakan persyaratan tambahan proyek untuk pengambilan dan ekspor baru.
