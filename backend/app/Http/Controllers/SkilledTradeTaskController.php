<?php

namespace App\Http\Controllers;

use Illuminate\Http\JsonResponse;

class SkilledTradeTaskController extends Controller
{
    private const TEAM_NAME = 'Pilot 1618 · KameraKita AI';

    private const TASKS = [
        [
            'id' => 'Repairs and DIY::Woodworking',
            'task_name' => 'Woodworking',
            'category' => 'Repairs and DIY',
            'estimated_minutes' => 10,
            'max_duration_minutes' => 20,
            'steps' => [
                'Siapkan kayu, alat ukur, dan perkakas di meja kerja',
                'Lakukan pengukuran, pemotongan, atau penghalusan secara berurutan',
                'Periksa hasil akhir dan rapikan area kerja sebelum berhenti',
            ],
            'donts' => [
                'Jangan memotong atau mengampelas di luar jangkauan kamera',
                'Jangan meninggalkan alat tajam menutupi objek utama',
            ],
        ],
        [
            'id' => 'Repairs and DIY::Home repair',
            'task_name' => 'Home repair',
            'category' => 'Repairs and DIY',
            'estimated_minutes' => 12,
            'max_duration_minutes' => 24,
            'steps' => [
                'Siapkan peralatan perbaikan yang dibutuhkan di area kerja',
                'Kerjakan perbaikan langkah demi langkah dengan kedua tangan terlihat',
                'Uji fungsi hasil perbaikan di akhir rekaman',
            ],
            'donts' => [
                'Jangan menampakkan data pribadi atau alamat rumah di kamera',
                'Jangan menjeda proses di tengah langkah perbaikan',
            ],
        ],
        [
            'id' => 'Crafts and sewing::Sewing',
            'task_name' => 'Sewing',
            'category' => 'Crafts and sewing',
            'estimated_minutes' => 15,
            'max_duration_minutes' => 30,
            'steps' => [
                'Siapkan kain, benang, dan jarum atau mesin jahit di meja',
                'Jahit mengikuti pola dengan gerakan tangan yang stabil',
                'Tunjukkan hasil jahitan selama 2–3 detik sebelum selesai',
            ],
            'donts' => [
                'Jangan menutupi area jahitan dengan lengan atau kepala',
                'Jangan mengganti proyek di tengah sesi rekaman',
            ],
        ],
        [
            'id' => 'Automotive::Automotive repair and maintenance',
            'task_name' => 'Automotive repair and maintenance',
            'category' => 'Automotive',
            'estimated_minutes' => 20,
            'max_duration_minutes' => 40,
            'steps' => [
                'Siapkan kunci dan komponen kendaraan di area yang cukup cahaya',
                'Lakukan pemeriksaan atau pemasangan komponen secara utuh',
                'Pastikan komponen terpasang aman sebelum mengakhiri rekaman',
            ],
            'donts' => [
                'Jangan merekam pelat nomor kendaraan atau dokumen pribadi',
                'Jangan menutup sudut pandang kamera dengan tubuh',
            ],
        ],
        [
            'id' => 'Technology and computing::Soldering and microsoldering',
            'task_name' => 'Soldering and microsoldering',
            'category' => 'Technology and computing',
            'estimated_minutes' => 10,
            'max_duration_minutes' => 20,
            'steps' => [
                'Siapkan papan sirkuit, solder, timah, dan pinset di meja kerja',
                'Lakukan penyolderan dengan kedua tangan terlihat jelas',
                'Periksa sambungan solder sebelum menghentikan rekaman',
            ],
            'donts' => [
                'Jangan keluar dari fokus kamera saat menyolder',
                'Jangan menutupi objek dengan asap atau lengan',
            ],
        ],
    ];

    public function index(): JsonResponse
    {
        $tasks = array_map(
            fn (array $task): array => $task + ['team_name' => self::TEAM_NAME],
            self::TASKS
        );

        return response()->json(['data' => $tasks]);
    }
}
