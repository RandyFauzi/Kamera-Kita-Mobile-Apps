<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('skilled_trade_tasks', function (Blueprint $table): void {
            $table->id();
            $table->string('task_name', 120);
            $table->string('category', 120);
            $table->text('description')->nullable();
            $table->string('team_name', 120)->default('Pilot 1618 · KameraKita AI');
            $table->unsignedSmallInteger('estimated_minutes')->default(10);
            $table->unsignedSmallInteger('max_duration_minutes')->default(20);
            $table->string('video_preview_url', 500)->nullable();
            $table->json('steps');
            $table->json('donts');
            $table->boolean('active')->default(true)->index();
            $table->unsignedInteger('sort_order')->default(0);
            $table->timestamps();
        });

        $now = now();
        $defaults = [
            [
                'task_name' => 'Woodworking',
                'category' => 'Repairs and DIY',
                'description' => 'Perekaman pengerjaan kayu mulai dari pengukuran, pemotongan, hingga finishing.',
                'estimated_minutes' => 10,
                'max_duration_minutes' => 20,
                'steps' => json_encode([
                    'Siapkan kayu, alat ukur, dan perkakas di meja kerja',
                    'Lakukan pengukuran, pemotongan, atau penghalusan secara berurutan',
                    'Periksa hasil akhir dan rapikan area kerja sebelum berhenti',
                ]),
                'donts' => json_encode([
                    'Jangan memotong atau mengampelas di luar jangkauan kamera',
                    'Jangan meninggalkan alat tajam menutupi objek utama',
                ]),
                'sort_order' => 1,
            ],
            [
                'task_name' => 'Home repair',
                'category' => 'Repairs and DIY',
                'description' => 'Perbaikan rumah tangga langkah demi langkah dengan kedua tangan terlihat.',
                'estimated_minutes' => 12,
                'max_duration_minutes' => 24,
                'steps' => json_encode([
                    'Siapkan peralatan perbaikan yang dibutuhkan di area kerja',
                    'Kerjakan perbaikan langkah demi langkah dengan kedua tangan terlihat',
                    'Uji fungsi hasil perbaikan di akhir rekaman',
                ]),
                'donts' => json_encode([
                    'Jangan menampakkan data pribadi atau alamat rumah di kamera',
                    'Jangan menjeda proses di tengah langkah perbaikan',
                ]),
                'sort_order' => 2,
            ],
            [
                'task_name' => 'Sewing',
                'category' => 'Textile and craft arts',
                'description' => 'Menjahit kain mengikuti pola dengan gerakan tangan yang stabil dan jelas.',
                'estimated_minutes' => 15,
                'max_duration_minutes' => 30,
                'steps' => json_encode([
                    'Siapkan kain, benang, dan jarum atau mesin jahit di meja',
                    'Jahit mengikuti pola dengan gerakan tangan yang stabil',
                    'Tunjukkan hasil jahitan selama 2–3 detik sebelum selesai',
                ]),
                'donts' => json_encode([
                    'Jangan menutupi area jahitan dengan lengan atau kepala',
                    'Jangan mengganti proyek di tengah sesi rekaman',
                ]),
                'sort_order' => 3,
            ],
            [
                'task_name' => 'Automotive repair and maintenance',
                'category' => 'Professional trades and industrial',
                'description' => 'Pemeriksaan atau pemasangan komponen kendaraan di area dengan pencahayaan cukup.',
                'estimated_minutes' => 20,
                'max_duration_minutes' => 40,
                'steps' => json_encode([
                    'Siapkan kunci dan komponen kendaraan di area yang cukup cahaya',
                    'Lakukan pemeriksaan atau pemasangan komponen secara utuh',
                    'Pastikan komponen terpasang aman sebelum mengakhiri rekaman',
                ]),
                'donts' => json_encode([
                    'Jangan merekam pelat nomor kendaraan atau dokumen pribadi',
                    'Jangan menutup sudut pandang kamera dengan tubuh',
                ]),
                'sort_order' => 4,
            ],
            [
                'task_name' => 'Soldering and microsoldering',
                'category' => 'Technology and computing',
                'description' => 'Penyolderan papan sirkuit elektronik dengan fokus kamera yang stabil.',
                'estimated_minutes' => 10,
                'max_duration_minutes' => 20,
                'steps' => json_encode([
                    'Siapkan papan sirkuit, solder, timah, dan pinset di meja kerja',
                    'Lakukan penyolderan dengan kedua tangan terlihat jelas',
                    'Periksa sambungan solder sebelum menghentikan rekaman',
                ]),
                'donts' => json_encode([
                    'Jangan keluar dari fokus kamera saat menyolder',
                    'Jangan menutupi objek dengan asap atau lengan',
                ]),
                'sort_order' => 5,
            ],
        ];

        foreach ($defaults as $row) {
            DB::table('skilled_trade_tasks')->insert($row + [
                'team_name' => 'Pilot 1618 · KameraKita AI',
                'active' => true,
                'created_at' => $now,
                'updated_at' => $now,
            ]);
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('skilled_trade_tasks');
    }
};
