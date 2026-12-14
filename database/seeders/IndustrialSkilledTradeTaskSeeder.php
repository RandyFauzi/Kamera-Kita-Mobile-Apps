<?php

namespace Database\Seeders;

use App\Models\SkilledTradeTask;
use Illuminate\Database\Seeder;

class IndustrialSkilledTradeTaskSeeder extends Seeder
{
    public function run(): void
    {
        $catalog = [
            'Repairs and DIY' => [
                ['Home repair', 'Perbaikan rumah tangga langkah demi langkah dengan kedua tangan dan alat terlihat jelas.', 12, 24],
                ['Appliance repair', 'Pembongkaran, diagnosis, dan perbaikan peralatan elektronik rumah tangga dari sudut pandang orang pertama.', 15, 30],
                ['Gardening and farming', 'Aktivitas berkebun atau bertani terstruktur dengan alat dan tanaman terlihat jelas.', 15, 30],
                ['Grafting and plant propagation', 'Teknik okulasi, cangkok, atau perbanyakan tanaman dengan detail tangan dan alat potong.', 10, 20],
                ['Furniture and multi-part assembly', 'Perakitan furnitur atau komponen bertahap dari awal hingga terpasang utuh.', 15, 30],
                ['Woodworking', 'Pengerjaan kayu mulai dari pengukuran, pemotongan, penghalusan, hingga perakitan.', 15, 30],
                ['Plumbing', 'Pemasangan, penyambungan, atau perbaikan pipa dan perlengkapan sanitasi.', 12, 25],
                ['Electrical work', 'Pemasangan atau perbaikan komponen kelistrikan secara aman dengan kedua tangan terlihat.', 12, 25],
                ['Bicycle maintenance', 'Perawatan, penyetelan rem/rantai, atau penggantian komponen sepeda.', 12, 24],
                ['Soldering electronics', 'Penyolderan komponen elektronik pada papan sirkuit dengan fokus kamera stabil.', 10, 20],
            ],
            'Textile and craft arts' => [
                ['Sewing', 'Menjahit kain mengikuti pola dengan gerakan tangan dan jarum/mesin yang jelas.', 15, 30],
                ['Knitting', 'Merajut benang menggunakan jarum rajut dengan pola gerakan tangan yang konsisten.', 15, 30],
                ['Crocheting', 'Merajut crochet menggunakan hakpen dengan fokus pada simpul dan tangan.', 15, 30],
                ['Loom weaving', 'Menenun benang pada alat tenun dengan gerakan tangan dan pakan terlihat jelas.', 15, 30],
                ['Leathercrafting', 'Pemotongan, pelubangan, dan penjahitan bahan kulit untuk membuat produk kerajinan.', 15, 30],
                ['Bookbinding', 'Penjilidan buku mulai dari pelipatan kertas, penjahitan punggung, hingga sampul.', 15, 30],
                ['Jewelry making', 'Pembuatan atau perakitan perhiasan detail menggunakan tang dan komponen kecil.', 12, 25],
                ['Pottery and ceramics', 'Pembentukan tanah liat atau keramik di meja putar maupun tangan.', 15, 30],
            ],
            'Professional trades and industrial' => [
                ['Automotive repair and maintenance', 'Pemeriksaan, pembongkaran, atau pemasangan komponen kendaraan dengan pencahayaan cukup.', 20, 40],
                ['Warehousing and logistics', 'Aktivitas gudang, penyortiran, pemindaian, dan penataan barang terstruktur.', 15, 30],
                ['Construction and woodworking', 'Pekerjaan konstruksi atau pertukangan kayu skala proyek dengan alat kerja profesional.', 15, 30],
                ['Laboratory work', 'Aktivitas kerja laboratorium terstruktur dengan peralatan dan prosedur yang jelas.', 15, 30],
                ['Heavy machinery controls', 'Pengoperasian panel kendali atau inspeksi komponen mesin berat (bukan berkendara di jalan).', 15, 30],
                ['Assembly line packaging', 'Pengepakan atau perakitan berurutan pada lini produksi dengan langkah kerja utuh.', 12, 25],
                ['Watch repair', 'Pembongkaran, pembersihan, atau penggantian komponen jam tangan presisi tinggi.', 15, 30],
                ['Model building', 'Perakitan model detail (bukan sekadar scale modeling pasif) dengan langkah jelas.', 15, 30],
                ['Small-engine servicing and carburetor cleaning', 'Servis mesin kecil dan pembersihan karburator langkah demi langkah.', 15, 30],
                ['Bicycle tuning', 'Penyetelan presisi drivetrain, wheel truing, dan komponen sepeda balap/gunung.', 12, 25],
                ['Woodworking joinery', 'Pembuatan sambungan kayu presisi (dovetail, mortise, tenon) dengan pahat dan gergaji.', 15, 30],
                ['Tire repair and mounting', 'Penambalan, pelepasan, dan pemasangan ban menggunakan alat bengkel.', 12, 25],
                ['Locksmithing and key cutting', 'Perbaikan silinder kunci atau pemotongan duplikat kunci dengan mesin dan kikir.', 10, 20],
                ['3D printer troubleshooting', 'Diagnosis, kalibrasi, dan perbaikan gangguan cetak pada printer 3D.', 12, 25],
            ],
            'Hobbies and arts' => [
                ['Drawing', 'Menggambar sketsa atau ilustrasi secara bertahap dari awal hingga selesai.', 15, 30],
                ['Painting', 'Melukis di kanvas/media dengan kuas dan palet terlihat jelas.', 15, 30],
                ['Ceramics', 'Pembentukan, pengukiran, atau glasir karya keramik.', 15, 30],
                ['Playing instruments', 'Memainkan alat musik dengan posisi tangan dan instrumen terlihat jelas (tanpa musik berhak cipta bermasalah).', 10, 20],
                ['Outdoor survival and camping', 'Keterampilan lapangan seperti membuat simpul, mendirikan tenda, atau menyiapkan peralatan camp.', 15, 30],
                ['Calligraphy', 'Penulisan kaligrafi menggunakan pena/kuas dengan goresan tangan terlihat jelas.', 10, 20],
            ],
            'Technology and computing' => [
                ['Using computers or devices (audio mixers, product demos)', 'Pengoperasian perangkat teknologi seperti audio mixer atau demo perangkat keras terstruktur.', 12, 25],
                ['VR and AR interaction', 'Interaksi perangkat VR/AR beserta pengontrol tangan terlihat jelas.', 10, 20],
                ['3D printer setup and maintenance', 'Perakitan awal, leveling bed, dan perawatan rutin printer 3D.', 15, 30],
                ['Smartphone screen replacement', 'Pembongkaran dan penggantian layar ponsel dengan alat servis presisi.', 15, 30],
                ['Laptop teardowns', 'Pembongkaran laptop untuk servis, pembersihan, atau upgrade komponen internal.', 15, 30],
                ['Soldering and microsoldering', 'Penyolderan atau microsoldering papan sirkuit elektronik dengan fokus stabil.', 12, 25],
                ['Camera, lighting and audio rig setup', 'Perakitan rig kamera, pencahayaan studio, dan mikrofon secara bertahap.', 12, 25],
                ['Printer and copier servicing', 'Perawatan, pembersihan, dan perbaikan komponen printer atau mesin fotokopi.', 15, 30],
                ['Network cabling', 'Crimping kabel LAN, penataan patch panel, dan pengujian koneksi jaringan.', 12, 25],
                ['Gaming console refurbishment', 'Pembongkaran, pembersihan termal, dan perbaikan konsol game.', 15, 30],
            ],
            'Specialised professional' => [
                ['Professional barista work', 'Pembuatan kopi profesional (dialing espresso, steaming, latte art) di area bar.', 10, 20],
                ['Professional floristry', 'Perangkaian bunga profesional mulai dari pemotongan batang hingga pembungkusan.', 12, 25],
                ['Sushi preparation', 'Persiapan dan pembentukan sushi profesional dengan teknik pisau dan bahan jelas.', 12, 25],
                ['Tea bar work', 'Penyeduhan dan penyajian teh spesialti dengan peralatan bar teh profesional.', 10, 20],
                ['Chef and knife work', 'Teknik pemotongan bahan profesional oleh juru masak (bukan memasak rumahan biasa).', 12, 25],
                ['Lab protocols (pipetting, titration)', 'Prosedur laboratorium presisi seperti pemipetan, titrasi, dan persiapan sampel.', 12, 25],
            ],
        ];

        $sharedDonts = [
            'Dilarang merekam orang di bawah 18 tahun, data pribadi/kesehatan, atau konten terlarang.',
            'Jangan mengulangi gerakan yang sama terus-menerus atau memotong tugas di tengah jalan.',
            'Hindari kategori ditolak: bersih-bersih rumah tangga, memasak rumahan, mengemudi, barber/HVAC, atau rekaman lama.',
        ];

        $order = 10;
        foreach ($catalog as $category => $items) {
            foreach ($items as [$name, $desc, $est, $max]) {
                SkilledTradeTask::query()->updateOrCreate(
                    ['domain' => 'industrial', 'task_name' => $name],
                    [
                        'category' => $category,
                        'description' => $desc,
                        'team_name' => 'Pilot 1618 · KameraKita AI',
                        'estimated_minutes' => $est,
                        'max_duration_minutes' => $max,
                        'steps' => [
                            'Pasang head-mount stabil menghadap area kerja agar kedua tangan dan alat terlihat penuh.',
                            "Jalankan aktivitas {$name} secara utuh dan berurutan dengan pencahayaan cukup.",
                            'Selesaikan pekerjaan hingga tuntas tanpa jeda panjang atau gerakan berulang yang sama.',
                        ],
                        'donts' => $sharedDonts,
                        'active' => true,
                        'sort_order' => $order,
                    ]
                );
                $order += 10;
            }
        }
    }
}
