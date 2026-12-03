<?php

namespace App\Http\Controllers;

use App\Models\SupportMessage;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class MobileSupportController extends Controller
{
    private const WELCOME_MESSAGE = 'Halo! Ada yang bisa kami bantu terkait tugas, sensor IMU, atau QC rekaman?';

    public function index(Request $request): JsonResponse
    {
        $messages = SupportMessage::query()
            ->where('user_id', $request->user()->id)
            ->orderBy('id')
            ->get();

        if ($messages->isEmpty()) {
            $welcome = SupportMessage::create([
                'user_id' => $request->user()->id,
                'sender' => 'bot',
                'message' => self::WELCOME_MESSAGE,
            ]);
            $messages = collect([$welcome]);
        }

        return response()->json([
            'data' => $messages->map(fn (SupportMessage $msg): array => $this->serialize($msg))->values(),
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'message' => 'required|string|max:2000',
        ]);

        $text = trim($data['message']);
        abort_if($text === '', 422, 'Pesan tidak boleh kosong.');

        $replyText = $this->contextualReply($text);
        [$userMessage, $botMessage] = DB::transaction(function () use ($request, $text, $replyText): array {
            $userId = $request->user()->id;

            return [
                SupportMessage::create(['user_id' => $userId, 'sender' => 'user', 'message' => $text]),
                SupportMessage::create(['user_id' => $userId, 'sender' => 'bot', 'message' => $replyText]),
            ];
        });

        return response()->json([
            'reply' => $replyText,
            'data' => [
                'reply' => $replyText,
                'user_message' => $this->serialize($userMessage),
                'bot_message' => $this->serialize($botMessage),
            ],
        ], 201);
    }

    private function serialize(SupportMessage $msg): array
    {
        return [
            'id' => (string) $msg->id,
            'text' => $msg->message,
            'message' => $msg->message,
            'sender' => $msg->sender,
            'from_user' => $msg->sender === 'user',
            'created_at' => $msg->created_at?->toIso8601String(),
        ];
    }

    private function contextualReply(string $message): string
    {
        $lower = mb_strtolower($message);
        if (str_contains($lower, 'imu') || str_contains($lower, 'sensor')) {
            return 'Pastikan ponsel stabil sebelum merekam dan tidak ada aplikasi lain yang mengunci sensor. Cek ulang IMU di halaman brief tugas.';
        }
        if (str_contains($lower, 'upload') || str_contains($lower, 'unggah')) {
            return 'Unggahan dilakukan dari halaman Review Klip setelah pemeriksaan lokal lolos. Pastikan koneksi stabil selama proses kirim.';
        }
        if (str_contains($lower, 'qc') || str_contains($lower, 'tolak') || str_contains($lower, 'revisi')) {
            return 'Jika klip ditolak atau perlu revisi saat QC, periksa catatan reviewer di portal admin dan pastikan kedua tangan selalu terlihat.';
        }

        return 'Terima kasih, pesan Anda sudah diterima tim dukungan Pilot 1618. Kami akan menindaklanjuti segera.';
    }
}
