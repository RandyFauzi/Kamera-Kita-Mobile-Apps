<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    public function up(): void
    {
        $now = now();

        $globalDonts = [
            'Jangan mengulang gerakan yang sama atau merekam klip yang hampir identik',
            'Tidak diterima: di bawah 18 tahun, konten terlarang/iklan/rekam medis, atau rekaman lama/sudah dijual di tempat lain',
            'Tidak diterima di kategori Industrial: HVAC, barbering, pekerjaan rumah tangga (bersih-bersih/laundry/cuci piring), olahraga, mengemudi kendaraan, review gadget, memasak/baking rumahan',
        ];

        $tasks = [
            // 1. Repairs and DIY (10)
            [
                'task_name' => 'Woodworking',
                'category' => 'Repairs and DIY',
                'description' => 'Perekaman pengerjaan kayu mulai dari pengukuran, pemotongan, perakitan, hingga finishing.',
                'estimated_minutes' => 10,
                'max_duration_minutes' => 20,
                'steps' => [
                    'Siapkan kayu, alat ukur, dan perkakas di meja kerja dengan pencahayaan cukup',
                    'Lakukan pengukuran, pemotongan, atau penghalusan secara berurutan dengan kedua tangan terlihat',
                    'Periksa hasil akhir dan rapikan area kerja selama 2–3 detik sebelum selesai',
                ],
                'donts' => [
                    'Jangan memotong atau mengampelas di luar jangkauan kamera',
                    'Jangan meninggalkan alat tajam menutupi objek utama',
                ],
            ],
            [
                'task_name' => 'Home repair',
                'category' => 'Repairs and DIY',
                'description' => 'Perbaikan rumah tangga langkah demi langkah (engsel, dinding, pintu, keran) dengan kedua tangan terlihat.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 24,
                'steps' => [
                    'Siapkan peralatan perbaikan yang dibutuhkan di area kerja',
                    'Kerjakan perbaikan secara nyata langkah demi langkah dengan kedua tangan terlihat',
                    'Uji fungsi hasil perbaikan di akhir rekaman',
                ],
                'donts' => [
                    'Jangan merekam walkthrough rumah tanpa tindakan perbaikan nyata',
                    'Jangan menampakkan data pribadi atau alamat rumah di kamera',
                ],
            ],
            [
                'task_name' => 'Appliance repair',
                'category' => 'Repairs and DIY',
                'description' => 'Pembongkaran, pengecekan, dan perbaikan peralatan elektronik rumah tangga (kipas, blender, mesin cuci, dll.).',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => [
                    'Pastikan perangkat terputus dari listrik dan siapkan obeng serta multimeter',
                    'Buka casing, periksa komponen rusak, lalu ganti atau perbaiki bagian tersebut',
                    'Pasang kembali casing dan tunjukkan hasil perakitan akhir',
                ],
                'donts' => [
                    'Jangan merekam pekerjaan HVAC (AC/pendingin ruangan tidak diterima)',
                    'Jangan menghalangi komponen internal dengan lengan atau bayangan',
                ],
            ],
            [
                'task_name' => 'Gardening and farming',
                'category' => 'Repairs and DIY',
                'description' => 'Aktivitas berkebun atau bertani terstruktur dengan langkah kerja teknis yang jelas (penanaman, pemangkasan, pemupukan).',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Siapkan media tanam, bibit, dan peralatan berkebun di area kerja',
                    'Lakukan tahapan penanaman, pemangkasan, atau perawatan tanaman secara berurutan',
                    'Tunjukkan hasil akhir tanaman atau bedengan yang sudah dikerjakan',
                ],
                'donts' => [
                    'Jangan merekam aktivitas berkebun generik tanpa langkah teknis yang jelas',
                    'Jangan merekam pemeliharaan ikan/akuarium (fishkeeping tidak diterima)',
                ],
            ],
            [
                'task_name' => 'Grafting and plant propagation',
                'category' => 'Repairs and DIY',
                'description' => 'Teknik okulasi, sambung pucuk, cangkok, atau perbanyakan tanaman secara presisi.',
                'estimated_minutes' => 10,
                'max_duration_minutes' => 20,
                'steps' => [
                    'Siapkan batang bawah, entres/stek, pisau steril, dan plastik pengikat',
                    'Lakukan penyayatan, penyambungan, dan pengikatan sambungan dengan fokus jelas',
                    'Tunjukkan hasil sambungan yang sudah terbungkus rapi',
                ],
                'donts' => [
                    'Jangan membiarkan kamera buram saat menyayat dan menyambung batang',
                    'Jangan memotong bagian penting proses di luar frame',
                ],
            ],
            [
                'task_name' => 'Furniture and multi-part assembly',
                'category' => 'Repairs and DIY',
                'description' => 'Perakitan furnitur atau komponen multi-bagian menggunakan baut, kunci L, dan panduan rakit.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => [
                    'Susun panel, sekrup, dan perkakas perakitan di area yang terang',
                    'Rakit komponen demi komponen dan kencangkan sambungan secara berurutan',
                    'Pastikan struktur furnitur stabil dan tampilkan hasil akhir',
                ],
                'donts' => [
                    'Jangan membelakangi kamera saat mengencangkan sambungan',
                    'Jangan merekam sekadar merapikan barang rumah tangga',
                ],
            ],
            [
                'task_name' => 'Plumbing',
                'category' => 'Repairs and DIY',
                'description' => 'Pemasangan, penyambungan, atau perbaikan pipa air, katup, seal tape, dan keran.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Siapkan pipa, fitting, seal tape, lem pipa, dan kunci pipa',
                    'Lakukan pemotongan, pembersihan drat, pemasangan seal, dan penyambungan pipa',
                    'Uji sambungan untuk memastikan tidak ada kebocoran',
                ],
                'donts' => [
                    'Jangan merekam area gelap tanpa pencahayaan tambahan',
                    'Jangan menutupi sambungan pipa dengan tubuh saat memasang',
                ],
            ],
            [
                'task_name' => 'Electrical work',
                'category' => 'Repairs and DIY',
                'description' => 'Pemasangan saklar, stopkontak, pengupasan kabel, penyambungan terminal, atau pengujian rangkaian listrik.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Pastikan aliran listrik aman dan siapkan tang kupas, obeng tespen, serta kabel',
                    'Kupas isolasi kabel, sambungkan ke terminal dengan benar, dan rapikan jalur kabel',
                    'Pasang penutup komponen dan periksa kekencangan sambungan',
                ],
                'donts' => [
                    'Jangan bekerja dengan kabel bertegangan tanpa prosedur keamanan',
                    'Jangan membiarkan detail terminal kabel keluar dari fokus kamera',
                ],
            ],
            [
                'task_name' => 'Bicycle maintenance',
                'category' => 'Repairs and DIY',
                'description' => 'Perawatan rutin sepeda seperti pembersihan rantai, pelumasan, penggantian kampas rem, atau ban dalam.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Posisikan sepeda stabil di stand atau area kerja terang beserta kunci L dan alat sepeda',
                    'Kerjakan langkah perawatan komponen sepeda secara berurutan',
                    'Putar roda atau uji rem untuk memastikan fungsi normal',
                ],
                'donts' => [
                    'Jangan merekam aktivitas bersepeda/olahraga (hanya perbaikan/perawatan)',
                    'Jangan menutupi area kerja rantai atau rem dengan lengan',
                ],
            ],
            [
                'task_name' => 'Soldering electronics',
                'category' => 'Repairs and DIY',
                'description' => 'Penyolderan komponen elektronik umum (kabel, resistor, konektor, modul DIY) di meja kerja.',
                'estimated_minutes' => 10,
                'max_duration_minutes' => 20,
                'steps' => [
                    'Siapkan solder, timah, fluks, dan komponen elektronik di atas alas tahan panas',
                    'Panaskan kaki komponen dan aplikasikan timah hingga sambungan mengkilap dan rapi',
                    'Potong sisa kaki komponen dan tunjukkan hasil solderan',
                ],
                'donts' => [
                    'Jangan keluar dari fokus kamera saat menyolder',
                    'Jangan menutupi titik solder dengan asap atau tangan',
                ],
            ],

            // 2. Textile and craft arts (8)
            [
                'task_name' => 'Sewing',
                'category' => 'Textile and craft arts',
                'description' => 'Menjahit kain mengikuti pola dengan tangan atau mesin jahit secara stabil dan jelas.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => [
                    'Siapkan kain, pola, benang, dan jarum atau mesin jahit di meja',
                    'Jahit mengikuti garis pola dengan gerakan tangan yang stabil dan terlihat',
                    'Tunjukkan hasil jahitan selama 2–3 detik sebelum selesai',
                ],
                'donts' => [
                    'Jangan menutupi area jarum/jahitan dengan lengan atau kepala',
                    'Jangan mengganti proyek di tengah sesi rekaman',
                ],
            ],
            [
                'task_name' => 'Knitting',
                'category' => 'Textile and craft arts',
                'description' => 'Merajut menggunakan dua jarum rajut (knitting needles) mengikuti pola tusukan yang jelas.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Siapkan benang rajut dan jarum knitting dengan pencahayaan meja yang baik',
                    'Kerjakan tusukan rajutan secara konsisten dengan posisi kedua tangan di tengah frame',
                    'Tunjukkan perkembangan pola rajutan di akhir rekaman',
                ],
                'donts' => [
                    'Jangan merekam gerakan monoton tanpa progres pola yang terlihat',
                    'Jangan menjauhkan tangan dari area fokus kamera',
                ],
            ],
            [
                'task_name' => 'Crocheting',
                'category' => 'Textile and craft arts',
                'description' => 'Merajut menggunakan hakpen (crochet hook) untuk membentuk pola rantai, tusuk tunggal, atau motif.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Siapkan benang dan hakpen sesuai ukuran di permukaan kerja yang kontras',
                    'Lakukan teknik rantai dan tusukan crochet secara bertahap dengan tangan terlihat jelas',
                    'Perlihatkan bentuk motif atau bagian rajutan yang sudah terbentuk',
                ],
                'donts' => [
                    'Jangan memakai latar belakang warna sama dengan benang sehingga detail hilang',
                    'Jangan menutup gerakan hakpen dengan jari',
                ],
            ],
            [
                'task_name' => 'Loom weaving',
                'category' => 'Textile and craft arts',
                'description' => 'Menenun kain atau pola tekstil menggunakan alat tenun (loom) dengan langkah lusi dan pakan yang jelas.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => [
                    'Siapkan alat tenun, benang lusi, dan shuttle benang pakan',
                    'Masukkan benang pakan, rapatkan sisir tenun, dan bentuk pola secara berurutan',
                    'Tunjukkan hasil tenunan yang terbentuk pada alat tenun',
                ],
                'donts' => [
                    'Jangan memotong bagian penting proses merapatkan benang',
                    'Jangan menggerakkan kamera terlalu cepat saat menenun',
                ],
            ],
            [
                'task_name' => 'Leathercrafting',
                'category' => 'Textile and craft arts',
                'description' => 'Kerajinan kulit mulai dari pemotongan pola, pelubangan jahitan, penjahitan pelana, hingga burnishing tepi.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => [
                    'Siapkan lembaran kulit, pola, pisau kulit, pahat lubang, dan benang lilin',
                    'Potong, lubangi, jahit, atau haluskan tepi kulit langkah demi langkah',
                    'Tunjukkan detail jahitan dan hasil akhir produk kulit',
                ],
                'donts' => [
                    'Jangan melakukan kerajinan acak tanpa langkah kerja terstruktur',
                    'Jangan menghalangi area pemotongan atau penjahitan dengan tangan',
                ],
            ],
            [
                'task_name' => 'Bookbinding',
                'category' => 'Textile and craft arts',
                'description' => 'Penjilidan buku manual meliputi pelipatan kuras kertas, penjahitan punggung buku, pengeleman, dan pemasangan sampul.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => [
                    'Siapkan lembaran kertas, bone folder, jarum jilid, benang, lem, dan sampul',
                    'Lipat, jahit punggung buku, atau rekatkan sampul secara berurutan',
                    'Rapikan dan tunjukkan hasil jilidan buku',
                ],
                'donts' => [
                    'Jangan keluar dari jangkauan kamera saat melipat atau menjahit kuras',
                    'Jangan meninggalkan peralatan berantakan menutupi objek buku',
                ],
            ],
            [
                'task_name' => 'Jewelry making',
                'category' => 'Textile and craft arts',
                'description' => 'Pembuatan atau perakitan perhiasan logam, kawat, atau manik-manik dengan tang presisi dan alat ukir/solder.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Siapkan bahan logam/kawat/batu, tang perhiasan, dan alas kerja kontras',
                    'Bentuk, rangkai, atau poles komponen perhiasan secara detail dengan kedua tangan terlihat',
                    'Tunjukkan hasil perhiasan dari jarak jelas sebelum berhenti',
                ],
                'donts' => [
                    'Jangan membiarkan objek kecil tidak fokus di kamera',
                    'Jangan merekam perakitan tanpa tahapan yang jelas',
                ],
            ],
            [
                'task_name' => 'Pottery and ceramics',
                'category' => 'Textile and craft arts',
                'description' => 'Pembentukan tanah liat di meja putar (wheel throwing), hand-building, trimming, atau glazing keramik.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => [
                    'Siapkan tanah liat, air, spons, dan alat bentuk keramik di meja atau roda putar',
                    'Bentuk, haluskan, atau kikis tanah liat secara bertahap hingga bentuk terlihat jelas',
                    'Tunjukkan bentuk akhir karya keramik sebelum mengakhiri rekaman',
                ],
                'donts' => [
                    'Jangan biarkan lensa terkena cipratan lumpur/air yang mengaburkan video',
                    'Jangan menghentikan rekaman sebelum satu tahap pembentukan selesai',
                ],
            ],

            // 3. Professional trades and industrial (14)
            [
                'task_name' => 'Automotive repair and maintenance',
                'category' => 'Professional trades and industrial',
                'description' => 'Pemeriksaan, servis, atau pemasangan komponen mobil/motor di bengkel dengan pencahayaan cukup.',
                'estimated_minutes' => 20,
                'max_duration_minutes' => 40,
                'steps' => [
                    'Siapkan kunci dan komponen kendaraan di area bengkel yang cukup cahaya',
                    'Lakukan pemeriksaan, pembongkaran, atau pemasangan komponen secara utuh',
                    'Pastikan komponen terpasang aman sebelum mengakhiri rekaman',
                ],
                'donts' => [
                    'Jangan merekam aktivitas mengemudi kendaraan (hanya perbaikan/perawatan)',
                    'Jangan merekam pelat nomor kendaraan atau dokumen pribadi',
                ],
            ],
            [
                'task_name' => 'Warehousing and logistics',
                'category' => 'Professional trades and industrial',
                'description' => 'Operasional gudang seperti pemindaian barcode, sortir paket, penataan rak, dan pengepakan logistik.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => [
                    'Siapkan barang, pemindai/label, dan area sortir atau rak gudang',
                    'Lakukan pemindaian, penyortiran, atau penataan barang sesuai prosedur logistik',
                    'Verifikasi susunan barang atau label sebelum menyelesaikan rekaman',
                ],
                'donts' => [
                    'Jangan menampakkan data pribadi pelanggan (alamat/nomor HP jelas pada resi)',
                    'Jangan merekam aktivitas berkemas pribadi di rumah',
                ],
            ],
            [
                'task_name' => 'Construction and woodworking',
                'category' => 'Professional trades and industrial',
                'description' => 'Pekerjaan konstruksi dan pertukangan profesional seperti pengukuran struktur, pemasangan rangka, atau pengecoran kecil.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 35,
                'steps' => [
                    'Siapkan material bangunan, meteran, waterpass, dan perkakas kerja',
                    'Lakukan pengukuran, pemotongan, atau pemasangan elemen konstruksi secara berurutan',
                    'Periksa kelurusan dan kekuatan sambungan di akhir sesi',
                ],
                'donts' => [
                    'Jangan merekam tur keliling bangunan tanpa pekerjaan nyata',
                    'Jangan abaikan keselamatan kerja atau menutup kamera dengan material',
                ],
            ],
            [
                'task_name' => 'Laboratory work',
                'category' => 'Professional trades and industrial',
                'description' => 'Pekerjaan laboratorium umum meliputi penyiapan sampel, penimbangan bahan, penggunaan alat gelas, dan pengukuran instrumen.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => [
                    'Kenakan APD lab dan siapkan alat gelas, sampel, serta instrumen di meja lab',
                    'Jalankan prosedur penyiapan atau pengujian sampel secara teratur dan jelas',
                    'Rapikan peralatan dan catat/tunjukkan hasil pengamatan non-rahasia',
                ],
                'donts' => [
                    'Jangan merekam rekam medis atau data pasien pribadi',
                    'Jangan menghalangi alat ukur atau tabung sampel dari sudut pandang kamera',
                ],
            ],
            [
                'task_name' => 'Heavy machinery controls',
                'category' => 'Professional trades and industrial',
                'description' => 'Pengoperasian panel kontrol, tuas, atau pengecekan instrumen kontrol alat berat/mesin industri statis.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Pastikan area sekitar aman dan panel kontrol terlihat jelas dalam frame',
                    'Operasikan tuas, tombol, atau kalibrasi panel kontrol mesin secara terukur',
                    'Kembalikan tuas ke posisi aman sebelum mengakhiri rekaman',
                ],
                'donts' => [
                    'Jangan merekam mengemudi kendaraan di jalan raya',
                    'Jangan merekam layar berisi informasi rahasia perusahaan',
                ],
            ],
            [
                'task_name' => 'Assembly line packaging',
                'category' => 'Professional trades and industrial',
                'description' => 'Proses pengemasan lini produksi/industri: pelipatan kemasan, pengisian produk, penyegelan, dan pelabelan.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Siapkan produk, material kemasan, alat segel, dan label di meja produksi',
                    'Lakukan pengemasan, penyegelan, dan pengecekan kualitas kemasan secara berurutan',
                    'Susun hasil kemasan rapi di area output',
                ],
                'donts' => [
                    'Jangan merekam gerakan identik berulang terlalu lama tanpa variasi tahap',
                    'Jangan merekam pengemasan barang pribadi rumah tangga',
                ],
            ],
            [
                'task_name' => 'Watch repair',
                'category' => 'Professional trades and industrial',
                'description' => 'Servis jam tangan presisi: pembukaan case back, penggantian baterai/strap, penyetelan mesin jam.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Siapkan alas kerja, pembuka case, pinset halus, dan obeng presisi dengan lampu terang',
                    'Buka casing jam, lakukan penggantian atau penyetelan komponen dengan fokus tajam',
                    'Tutup kembali casing dan pastikan jam berjalan normal',
                ],
                'donts' => [
                    'Jangan merekam dengan fokus kabur pada komponen jam yang kecil',
                    'Jangan menutupi mesin jam dengan tangan',
                ],
            ],
            [
                'task_name' => 'Model building',
                'category' => 'Professional trades and industrial',
                'description' => 'Pembuatan model arsitektur, prototipe industri, atau maket fungsional dengan pemotongan dan perakitan terstruktur.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => [
                    'Siapkan bahan maket/prototipe, penggaris besi, cutter presisi, dan perekat',
                    'Ukur, potong, dan rakit bagian model sesuai rancangan secara berurutan',
                    'Periksa kekokohan sambungan dan tampilkan bentuk prototipe',
                ],
                'donts' => [
                    'Jangan merekam scale modeling hobi (kit plastik/miniatur hobi tidak diterima)',
                    'Jangan memotong di luar bidang pandang kamera',
                ],
            ],
            [
                'task_name' => 'Small-engine servicing and carburetor cleaning',
                'category' => 'Professional trades and industrial',
                'description' => 'Servis mesin kecil (genset, mesin potong rumput, pompa air) termasuk pembongkaran dan pembersihan karburator.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 35,
                'steps' => [
                    'Siapkan mesin kecil, kunci pas, cairan pembersih karburator, dan wadah baut',
                    'Bongkar karburator/busi, bersihkan jet serta ruang pelampung, lalu rakit kembali',
                    'Pastikan semua baut terpasang rapat dan tunjukkan hasil rakitan',
                ],
                'donts' => [
                    'Jangan bekerja di area minim cahaya hingga detail komponen tidak terlihat',
                    'Jangan menutup posisi karburator dengan tubuh saat membongkar',
                ],
            ],
            [
                'task_name' => 'Bicycle tuning',
                'category' => 'Professional trades and industrial',
                'description' => 'Penyetelan presisi sepeda: indexing derailleur/operan gigi, truing pelek, penyetelan rem hidrolik/mekanik.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Pasang sepeda pada repair stand dan siapkan kunci L, obeng, serta kunci jari-jari',
                    'Setel tegangan kabel, batas H/L derailleur, atau kelurusan cakram/pelek secara presisi',
                    'Uji perpindahan gigi atau putaran roda untuk memastikan setelan halus',
                ],
                'donts' => [
                    'Jangan merekam aktivitas bersepeda di luar bengkel',
                    'Jangan menghalangi pandangan ke derailleur atau kaliper rem',
                ],
            ],
            [
                'task_name' => 'Woodworking joinery',
                'category' => 'Professional trades and industrial',
                'description' => 'Pembuatan sambungan kayu presisi (mortise & tenon, dovetail, finger joint) menggunakan pahat, gergaji, dan klem.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => [
                    'Tandai garis sambungan kayu dengan siku, marking gauge, dan pensil',
                    'Potong dan pahat bagian sambungan kayu secara bertahap hingga presisi',
                    'Uji kecocokan sambungan (dry fit) dan tunjukkan hasil akhirnya',
                ],
                'donts' => [
                    'Jangan membiarkan serbuk kayu atau lengan menutupi garis sambungan',
                    'Jangan melewatkan tahap uji pasang sambungan',
                ],
            ],
            [
                'task_name' => 'Tire repair and mounting',
                'category' => 'Professional trades and industrial',
                'description' => 'Tambal ban, pelepasan dan pemasangan ban pada pelek, serta pengecekan tekanan angin di bengkel.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Siapkan ban, cungkil ban/mesin tire changer, kit tambal, dan pengukur tekanan',
                    'Lepas ban, temukan dan tambal kebocoran, lalu pasang kembali ke pelek',
                    'Isi angin sesuai standar dan periksa tidak ada kebocoran',
                ],
                'donts' => [
                    'Jangan merekam pelat nomor kendaraan atau aktivitas mengemudi',
                    'Jangan membelakangi kamera saat menambal atau memasang ban',
                ],
            ],
            [
                'task_name' => 'Locksmithing and key cutting',
                'category' => 'Professional trades and industrial',
                'description' => 'Duplikasi kunci pada mesin key cutting, perakitan ulang silinder kunci (rekeying), dan perbaikan mekanisme kunci.',
                'estimated_minutes' => 10,
                'max_duration_minutes' => 20,
                'steps' => [
                    'Siapkan bahan kunci kosong, mesin duplikasi atau kit pin silinder kunci',
                    'Lakukan penjepitan, pemotongan/kikir kunci, atau penyusunan pin silinder dengan jelas',
                    'Uji kunci pada silinder untuk memastikan putaran lancar',
                ],
                'donts' => [
                    'Jangan menampakkan data alamat rumah atau identitas pemilik kunci',
                    'Jangan menghalangi pisau pemotong atau silinder dari kamera',
                ],
            ],
            [
                'task_name' => '3D printer troubleshooting',
                'category' => 'Professional trades and industrial',
                'description' => 'Diagnosa dan perbaikan masalah printer 3D seperti nozzle tersumbat, ekstruder selip, belt kendur, atau bed tidak rata.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Identifikasi kendala pada printer 3D dan siapkan kunci L, jarum nozzle, atau suku cadang',
                    'Lakukan pembongkaran hotend/ekstruder, pembersihan, atau penyetelan mekanis',
                    'Jalankan uji ekstrusi atau homing untuk memastikan masalah teratasi',
                ],
                'donts' => [
                    'Jangan merekam hanya saat printer mencetak otomatis tanpa interaksi tangan',
                    'Jangan menutupi area hotend atau bed dengan lengan',
                ],
            ],

            // 4. Hobbies and arts (6)
            [
                'task_name' => 'Drawing',
                'category' => 'Hobbies and arts',
                'description' => 'Menggambar sketsa atau ilustrasi di atas kertas menggunakan pensil, tinta, atau charcoal secara bertahap.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Siapkan kertas gambar dan alat gambar (pensil, pena, penghapus) di meja terang',
                    'Buat sketsa dasar, tambahkan detail, dan arsir secara bertahap',
                    'Tunjukkan hasil gambar keseluruhan selama 2–3 detik di akhir rekaman',
                ],
                'donts' => [
                    'Jangan merekam coretan acak tanpa struktur atau langkah yang jelas',
                    'Jangan biarkan bayangan kepala menutupi kertas gambar',
                ],
            ],
            [
                'task_name' => 'Painting',
                'category' => 'Hobbies and arts',
                'description' => 'Melukis di kanvas atau kertas dengan cat air, akrilik, atau minyak mulai dari pencampuran warna hingga detail.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => [
                    'Siapkan kanvas/kertas, palet cat, kuas, dan air/pelarut di area kerja',
                    'Campur warna di palet dan aplikasikan lapisan cat serta detail secara bertahap',
                    'Tampilkan hasil lukisan secara penuh sebelum mengakhiri rekaman',
                ],
                'donts' => [
                    'Jangan memotong proses pencampuran atau sapuan kuas dari frame',
                    'Jangan merekam dengan pencahayaan terlalu redup hingga warna tidak terlihat',
                ],
            ],
            [
                'task_name' => 'Ceramics',
                'category' => 'Hobbies and arts',
                'description' => 'Pembentukan, pengukiran permukaan, atau pewarnaan glasir pada karya keramik secara manual.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => [
                    'Siapkan objek keramik/tanah liat, alat ukir, spons, atau kuas glasir',
                    'Lakukan pembentukan, pengukiran motif, atau pengaplikasian glasir secara rapi',
                    'Perlihatkan hasil keramik dari sudut yang jelas',
                ],
                'donts' => [
                    'Jangan membuat kerajinan tanpa tahapan proses yang terstruktur',
                    'Jangan biarkan kamera buram saat mengerjakan detail permukaan',
                ],
            ],
            [
                'task_name' => 'Playing instruments',
                'category' => 'Hobbies and arts',
                'description' => 'Memainkan alat musik (gitar, piano, biola, drum, dll.) dengan posisi tangan dan instrumen terlihat jelas.',
                'estimated_minutes' => 10,
                'max_duration_minutes' => 20,
                'steps' => [
                    'Siapkan alat musik dan pastikan posisi kamera menangkap kedua tangan dengan jelas',
                    'Mainkan latihan tangga nada, akor, atau komposisi musik secara utuh',
                    'Akhiri permainan dengan stabil sebelum menghentikan rekaman',
                ],
                'donts' => [
                    'Jangan memutar musik rekaman berhak cipta sebagai latar belakang',
                    'Jangan mengulang satu ketukan pendek secara monoton',
                ],
            ],
            [
                'task_name' => 'Outdoor survival and camping',
                'category' => 'Hobbies and arts',
                'description' => 'Keterampilan luar ruang seperti membuat simpul tali, mendirikan tenda/tarp, atau menata perlengkapan camping teknis.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Siapkan tali, pasak, tenda/tarp, atau peralatan survival di area terbuka',
                    'Demonstrasikan langkah pembuatan simpul, pemasangan tenda, atau teknik survival secara urut',
                    'Uji kekencangan simpul atau struktur tenda di akhir rekaman',
                ],
                'donts' => [
                    'Jangan merekam aktivitas olahraga, jalan santai, atau vlog wisata',
                    'Jangan merekam penggunaan api di area tidak aman',
                ],
            ],
            [
                'task_name' => 'Calligraphy',
                'category' => 'Hobbies and arts',
                'description' => 'Menulis kaligrafi menggunakan pena celup, brush pen, atau kuas tinta dengan kontrol goresan yang jelas.',
                'estimated_minutes' => 10,
                'max_duration_minutes' => 20,
                'steps' => [
                    'Siapkan kertas kaligrafi, tinta, dan pena/kuas di meja datar yang terang',
                    'Tulis huruf atau kalimat kaligrafi dengan ritme goresan yang stabil dan fokus',
                    'Tampilkan hasil tulisan kaligrafi utuh selama 2–3 detik',
                ],
                'donts' => [
                    'Jangan menutupi ujung pena dengan tangan dari sudut kamera',
                    'Jangan merekam dengan sudut miring berlebihan hingga huruf tak terbaca',
                ],
            ],

            // 5. Technology and computing (10)
            [
                'task_name' => 'Soldering and microsoldering',
                'category' => 'Technology and computing',
                'description' => 'Penyolderan papan sirkuit elektronik dan komponen SMD/mikro dengan fokus kamera yang stabil.',
                'estimated_minutes' => 10,
                'max_duration_minutes' => 20,
                'steps' => [
                    'Siapkan papan sirkuit, solder/hot air, timah, fluks, dan pinset di meja kerja',
                    'Lakukan penyolderan atau pelepasan komponen PCB dengan kedua tangan terlihat jelas',
                    'Periksa kebersihan dan kerapian sambungan solder sebelum selesai',
                ],
                'donts' => [
                    'Jangan keluar dari fokus kamera saat menyolder',
                    'Jangan menutupi objek dengan asap atau lengan',
                ],
            ],
            [
                'task_name' => 'Using computers or devices (audio mixers, product demos)',
                'category' => 'Technology and computing',
                'description' => 'Pengoperasian perangkat keras profesional seperti audio mixer, synthesizer, MIDI controller, atau demo teknis perangkat.',
                'estimated_minutes' => 10,
                'max_duration_minutes' => 20,
                'steps' => [
                    'Siapkan perangkat (audio mixer/controller/komputer) dengan tombol dan indikator terlihat jelas',
                    'Lakukan pengaturan fader, routing kabel, atau demo fungsi teknis perangkat secara terstruktur',
                    'Tunjukkan hasil konfigurasi akhir pada perangkat',
                ],
                'donts' => [
                    'Jangan membuat konten review/unboxing gadget bergaya YouTube',
                    'Jangan menampakkan password, email pribadi, atau data sensitif di layar',
                ],
            ],
            [
                'task_name' => 'VR and AR interaction',
                'category' => 'Technology and computing',
                'description' => 'Pemasangan, kalibrasi, dan interaksi pengendali headset VR/AR dengan gerakan tangan yang jelas.',
                'estimated_minutes' => 10,
                'max_duration_minutes' => 20,
                'steps' => [
                    'Siapkan headset VR/AR dan controller di ruang yang cukup luas dan terang',
                    'Lakukan penyesuaian strap/lensa, pairing controller, dan interaksi kontrol secara jelas',
                    'Letakkan perangkat kembali dengan rapi di akhir sesi',
                ],
                'donts' => [
                    'Jangan merekam sekadar review produk atau promosi iklan',
                    'Jangan biarkan tangan keluar dari area tangkapan kamera',
                ],
            ],
            [
                'task_name' => '3D printer setup and maintenance',
                'category' => 'Technology and computing',
                'description' => 'Perakitan awal, pemasangan filamen, kalibrasi bed leveling, dan pelumasan rutin printer 3D.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => [
                    'Siapkan printer 3D, gulungan filamen, kunci L, dan kertas kalibrasi',
                    'Lakukan pemasangan filamen, leveling bed, atau pelumasan sumbu secara berurutan',
                    'Verifikasi gerakan sumbu dan suhu nozzle sebelum selesai',
                ],
                'donts' => [
                    'Jangan merekam proses cetak panjang tanpa aksi teknis manusia',
                    'Jangan menghalangi area nozzle dan bed dengan tubuh',
                ],
            ],
            [
                'task_name' => 'Smartphone screen replacement',
                'category' => 'Technology and computing',
                'description' => 'Pembongkaran layar smartphone, pelepasan konektor fleksibel, pembersihan frame, dan pemasangan layar baru.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => [
                    'Siapkan obeng presisi, spudger, lem LCD, dan layar pengganti di alas kerja ESD',
                    'Lepas layar lama, bersihkan sisa perekat frame, pasang fleksibel, dan uji layar baru',
                    'Rekatkan layar dan tampilkan tampilan layar menyala normal',
                ],
                'donts' => [
                    'Jangan menampakkan data pribadi, PIN, atau foto pengguna di layar HP',
                    'Jangan merekam di luar fokus saat melepas konektor fleksibel',
                ],
            ],
            [
                'task_name' => 'Laptop teardowns',
                'category' => 'Technology and computing',
                'description' => 'Pembongkaran laptop untuk pembersihan kipas, penggantian pasta termal, upgrade RAM/SSD, atau servis motherboard.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 35,
                'steps' => [
                    'Siapkan obeng presisi, pry tool, wadah sekrup, dan komponen pengganti di meja kerja',
                    'Buka penutup bawah, lepas konektor baterai, lalu bongkar atau ganti komponen secara urut',
                    'Pasang kembali penutup dan sekrup dengan rapi sebelum selesai',
                ],
                'donts' => [
                    'Jangan menampakkan stiker serial/data pribadi pelanggan secara jelas',
                    'Jangan menutupi motherboard dengan lengan saat bekerja',
                ],
            ],
            [
                'task_name' => 'Camera, lighting and audio rig setup',
                'category' => 'Technology and computing',
                'description' => 'Perakitan rig kamera, pemasangan lensa/cage, penataan tripod, lampu studio, dan mikrofon.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Siapkan bodi kamera, lensa, cage/rig, tripod, lampu, dan kabel audio',
                    'Rakit komponen rig, pasang mikrofon, dan atur koneksi serta posisi pencahayaan',
                    'Uji kestabilan rig dan fungsi pencahayaan/audio di akhir rekaman',
                ],
                'donts' => [
                    'Jangan merekam sesi fotografi biasa (hanya perakitan teknis rig/peralatan)',
                    'Jangan merekam review produk bergaya promosi',
                ],
            ],
            [
                'task_name' => 'Printer and copier servicing',
                'category' => 'Technology and computing',
                'description' => 'Perawatan dan perbaikan printer atau mesin fotokopi: pembersihan roller, printhead, penggantian toner/tinta, atau perbaikan paper jam.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => [
                    'Matikan mesin bila perlu dan siapkan obeng, kain bebas serat, serta suku cadang',
                    'Buka cover servis, bersihkan atau ganti komponen roller/kartrid/printhead',
                    'Tutup kembali unit dan lakukan tes cetak halaman uji',
                ],
                'donts' => [
                    'Jangan menampakkan dokumen cetak yang berisi data pribadi atau rahasia',
                    'Jangan menghalangi bagian dalam mesin saat membongkar',
                ],
            ],
            [
                'task_name' => 'Network cabling',
                'category' => 'Technology and computing',
                'description' => 'Pembuatan kabel LAN/Ethernet: pengupasan kabel UTP, penyusunan warna T568B/A, crimping RJ45, penataan patch panel, dan tes LAN.',
                'estimated_minutes' => 10,
                'max_duration_minutes' => 20,
                'steps' => [
                    'Siapkan kabel UTP, konektor RJ45, tang crimping, dan LAN cable tester',
                    'Kupas jaket kabel, susun urutan warna, potong rata, lalu crimp konektor RJ45',
                    'Uji kabel menggunakan LAN tester dan tunjukkan indikator lampu menyala berurutan',
                ],
                'donts' => [
                    'Jangan menjauhkan ujung kabel dari kamera saat menyusun warna pin',
                    'Jangan menampakkan kredensial jaringan atau alamat IP privat sensitif',
                ],
            ],
            [
                'task_name' => 'Gaming console refurbishment',
                'category' => 'Technology and computing',
                'description' => 'Pembersihan internal, penggantian pasta termal, servis stik/joystick, atau perbaikan port konsol game.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 35,
                'steps' => [
                    'Siapkan konsol/controller, obeng Torx/presisi, kuas ESD, dan pasta termal/komponen pengganti',
                    'Bongkar casing, bersihkan debu/heatsink, ganti pasta atau komponen, lalu rakit kembali',
                    'Pastikan semua sekrup terpasang rapi dan tampilkan hasil akhir unit',
                ],
                'donts' => [
                    'Jangan merekam aktivitas bermain game (hanya pembongkaran dan perbaikan)',
                    'Jangan membiarkan kamera buram pada komponen kecil papan sirkuit',
                ],
            ],

            // 6. Specialised professional (6)
            [
                'task_name' => 'Professional barista work',
                'category' => 'Specialised professional',
                'description' => 'Proses kerja barista profesional di kedai kopi: dosing, tamping, ekstraksi espresso, steaming susu, dan latte art.',
                'estimated_minutes' => 10,
                'max_duration_minutes' => 20,
                'steps' => [
                    'Siapkan portafilter, biji kopi, tamper, milk pitcher, dan mesin espresso komersial',
                    'Lakukan penggilingan, tamping, ekstraksi espresso, steaming susu, dan penuangan',
                    'Bersihkan steam wand dan tampilkan hasil minuman siap saji',
                ],
                'donts' => [
                    'Jangan merekam membuat kopi instan/rumahan biasa',
                    'Jangan membelakangi kamera saat tamping atau menuang latte art',
                ],
            ],
            [
                'task_name' => 'Professional floristry',
                'category' => 'Specialised professional',
                'description' => 'Perangkaian bunga profesional: pembersihan batang, penyusunan komposisi buket/vas, pengikatan, dan wrapping.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Siapkan bunga potong, daun pelengkap, gunting bunga, floral tape, dan kertas wrapping',
                    'Potong batang, susun komposisi spiral buket atau rangkaian vas, lalu ikat dan bungkus rapi',
                    'Tampilkan hasil rangkaian bunga secara utuh di akhir rekaman',
                ],
                'donts' => [
                    'Jangan merekam sekadar menyiram tanaman pot rumahan',
                    'Jangan menutupi proses penyusunan bunga dengan tubuh',
                ],
            ],
            [
                'task_name' => 'Sushi preparation',
                'category' => 'Specialised professional',
                'description' => 'Persiapan sushi profesional di dapur komersial: pemotongan ikan/bahan, pembentukan nigiri/maki dengan makisu, dan plating.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Siapkan nasi sushi, nori, ikan/isian, pisau yanagiba, dan bambu penggulung di meja kerja bersih',
                    'Potong bahan, bentuk nigiri atau gulung maki secara presisi dengan kedua tangan terlihat',
                    'Potong gulungan sushi dan tata rapi di piring saji',
                ],
                'donts' => [
                    'Jangan merekam memasak atau baking rumahan biasa (home cooking tidak diterima)',
                    'Jangan abaikan kebersihan area kerja dan fokus kamera pada tangan',
                ],
            ],
            [
                'task_name' => 'Tea bar work',
                'category' => 'Specialised professional',
                'description' => 'Penyajian teh profesional di tea bar: penimbangan daun teh/matcha, whisking/steeping presisi suhu, dan penyajian.',
                'estimated_minutes' => 10,
                'max_duration_minutes' => 20,
                'steps' => [
                    'Siapkan timbangan, daun teh/bubuk matcha, chasen/teko seduh, dan air bersuhu terukur',
                    'Lakukan penakaran, penyeduhan/pengocokan teh, dan penyaringan secara berurutan',
                    'Tuang ke cangkir saji dan rapikan peralatan tea bar',
                ],
                'donts' => [
                    'Jangan merekam sekadar menyeduh teh celup di dapur rumah',
                    'Jangan menutupi proses penuangan atau whisking dengan lengan',
                ],
            ],
            [
                'task_name' => 'Chef and knife work',
                'category' => 'Specialised professional',
                'description' => 'Teknik pisau profesional dan prep dapur komersial (julienne, brunoise, filleting, trimming) dengan kecepatan dan presisi chef.',
                'estimated_minutes' => 10,
                'max_duration_minutes' => 20,
                'steps' => [
                    'Siapkan talenan stabil, pisau chef tajam, dan bahan masakan di stasiun prep dapur',
                    'Lakukan teknik pemotongan presisi dengan posisi jari aman dan konsisten',
                    'Kumpulkan hasil potongan rapi ke wadah prep di akhir rekaman',
                ],
                'donts' => [
                    'Jangan merekam memasak atau baking rumahan biasa (home cooking/baking tidak diterima)',
                    'Jangan membiarkan tangan keluar dari area talenan yang terekam kamera',
                ],
            ],
            [
                'task_name' => 'Lab protocols (pipetting, titration)',
                'category' => 'Specialised professional',
                'description' => 'Protokol laboratorium presisi tinggi seperti mikropipeting, titrasi buret, pengenceran serial, dan persiapan reagen.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 25,
                'steps' => [
                    'Siapkan mikropipet/buret, tip steril, larutan reagen, dan labu Erlenmeyer di meja lab',
                    'Lakukan pengambilan volume, titrasi tetes demi tetes, atau pencampuran larutan dengan jelas',
                    'Amati perubahan warna/skala ukur dan rapikan alat sesuai protokol lab',
                ],
                'donts' => [
                    'Jangan merekam data medis pasien atau label rahasia',
                    'Jangan menghalangi ujung pipet, buret, atau labu reaksi dari kamera',
                ],
            ],
        ];

        foreach ($tasks as $index => $task) {
            $sortOrder = $index + 1;
            $payload = [
                'domain' => 'industrial',
                'task_name' => $task['task_name'],
                'category' => $task['category'],
                'description' => $task['description'],
                'team_name' => 'Pilot 1618 · KameraKita AI',
                'estimated_minutes' => $task['estimated_minutes'],
                'max_duration_minutes' => $task['max_duration_minutes'],
                'steps' => json_encode($task['steps'], JSON_UNESCAPED_UNICODE),
                'donts' => json_encode(array_merge($task['donts'], $globalDonts), JSON_UNESCAPED_UNICODE),
                'active' => true,
                'sort_order' => $sortOrder,
                'updated_at' => $now,
            ];

            $existing = DB::table('skilled_trade_tasks')
                ->where('domain', 'industrial')
                ->where('task_name', $task['task_name'])
                ->first();

            if ($existing) {
                DB::table('skilled_trade_tasks')
                    ->where('id', $existing->id)
                    ->update($payload);
            } else {
                DB::table('skilled_trade_tasks')->insert($payload + [
                    'created_at' => $now,
                ]);
            }
        }
    }

    public function down(): void
    {
        // Keep seeded tasks intact on rollback to avoid losing admin edits.
    }
};
