<?php

namespace App\Http\Controllers;

use App\Mail\EmailOtpMail;
use App\Models\EmailOtp;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Laravel\Sanctum\PersonalAccessToken;

class MobileAuthController extends Controller
{
    private const PROFILE_FIELDS = [
        'id',
        'name',
        'email',
        'role',
        'height_cm',
        'country_code',
        'country',
        'region',
        'workplace_type',
        'recorder_role',
    ];

    private const OTP_TTL_MINUTES = 10;
    private const OTP_RESEND_COOLDOWN_SECONDS = 60;
    private const OTP_MAX_ATTEMPTS = 5;

    public function sendOtp(Request $request)
    {
        $data = $request->validate([
            'email' => 'required|email|max:254',
        ]);
        $email = strtolower(trim($data['email']));

        $existingUser = User::query()->where('email', $email)->first();
        if ($existingUser && ! $existingUser->active) {
            abort(403, 'Akun Anda sedang dinonaktifkan.');
        }

        $recentOtp = EmailOtp::query()
            ->where('email', $email)
            ->whereNull('consumed_at')
            ->latest('id')
            ->first();

        if ($recentOtp && $recentOtp->created_at) {
            $elapsed = (int) now()->diffInSeconds($recentOtp->created_at, absolute: true);
            if ($recentOtp->created_at->gt(now()->subSeconds(self::OTP_RESEND_COOLDOWN_SECONDS))) {
                $wait = max(1, self::OTP_RESEND_COOLDOWN_SECONDS - $elapsed);
                return response()->json([
                    'message' => "Tunggu {$wait} detik sebelum meminta kode OTP baru.",
                    'resend_after' => $wait,
                ], 429);
            }
        }

        $code = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);

        DB::transaction(function () use ($email, $code, $request): void {
            EmailOtp::query()
                ->where('email', $email)
                ->whereNull('consumed_at')
                ->update(['consumed_at' => now()]);

            EmailOtp::query()->create([
                'email' => $email,
                'code_hash' => Hash::make($code),
                'attempts' => 0,
                'expires_at' => now()->addMinutes(self::OTP_TTL_MINUTES),
                'ip_address' => $request->ip(),
            ]);
        });

        $this->deliverOtpEmail($email, $code);

        return response()->json([
            'sent' => true,
            'requires_name' => $existingUser === null,
            'resend_after' => self::OTP_RESEND_COOLDOWN_SECONDS,
            'expires_in' => self::OTP_TTL_MINUTES * 60,
        ]);
    }

    private function deliverOtpEmail(string $email, string $code): void
    {
        $resendKey = trim((string) config('services.resend.key', ''));
        if ($resendKey !== '') {
            $fromAddress = trim((string) config('mail.from.address', 'onboarding@resend.dev'));
            if ($fromAddress === '' || $fromAddress === 'hello@example.com') {
                $fromAddress = 'onboarding@resend.dev';
            }
            $fromName = trim((string) config('mail.from.name', 'KameraKita AI'));
            $html = view('emails.otp', [
                'code' => $code,
                'expiresMinutes' => self::OTP_TTL_MINUTES,
            ])->render();

            $res = Http::withToken($resendKey)
                ->timeout(15)
                ->post('https://api.resend.com/emails', [
                    'from' => "{$fromName} <{$fromAddress}>",
                    'to' => [$email],
                    'subject' => "Kode Verifikasi KameraKita: {$code}",
                    'html' => $html,
                ]);

            if (! $res->successful()) {
                Log::error('Resend OTP delivery failed', [
                    'email' => $email,
                    'status' => $res->status(),
                    'body' => $res->body(),
                ]);
                abort(502, 'Gagal mengirim email OTP. Pastikan alamat email valid dan coba lagi.');
            }

            return;
        }

        Mail::to($email)->send(new EmailOtpMail($code, self::OTP_TTL_MINUTES));
    }

    public function verifyOtp(Request $request)
    {
        $data = $request->validate([
            'email' => 'required|email|max:254',
            'code' => 'required|string|size:6',
            'name' => 'nullable|string|max:120',
        ]);
        $email = strtolower(trim($data['email']));
        $code = trim($data['code']);

        $otp = EmailOtp::query()
            ->where('email', $email)
            ->whereNull('consumed_at')
            ->latest('id')
            ->first();

        if (! $otp || $otp->expires_at->isPast()) {
            throw ValidationException::withMessages([
                'code' => 'Kode OTP tidak ditemukan atau sudah kedaluwarsa.',
            ]);
        }

        if ($otp->attempts >= self::OTP_MAX_ATTEMPTS) {
            $otp->update(['consumed_at' => now()]);
            throw ValidationException::withMessages([
                'code' => 'Terlalu banyak percobaan salah. Silakan minta kode OTP baru.',
            ]);
        }

        if (! Hash::check($code, $otp->code_hash)) {
            $otp->increment('attempts');
            throw ValidationException::withMessages([
                'code' => 'Kode OTP salah.',
            ]);
        }

        [$token, $user] = DB::transaction(function () use ($email, $data, $otp): array {
            $lockedOtp = EmailOtp::query()->whereKey($otp->id)->lockForUpdate()->first();
            abort_unless($lockedOtp && $lockedOtp->consumed_at === null, 422, 'Kode OTP sudah digunakan.');
            $lockedOtp->update(['consumed_at' => now()]);

            $user = User::query()->where('email', $email)->lockForUpdate()->first();
            if ($user) {
                abort_unless($user->active, 403, 'Akun Anda sedang dinonaktifkan.');
                if ($user->email_verified_at === null) {
                    $user->update(['email_verified_at' => now()]);
                }
            } else {
                $name = trim((string) ($data['name'] ?? ''));
                if ($name === '') {
                    throw ValidationException::withMessages([
                        'name' => 'Nama lengkap wajib diisi untuk pendaftaran baru.',
                    ]);
                }
                $user = User::query()->create([
                    'name' => $name,
                    'email' => $email,
                    'role' => 'worker_industrial',
                    'password' => Hash::make(Str::random(32)),
                    'active' => true,
                    'email_verified_at' => now(),
                ]);
            }

            $token = $user->createToken(
                'kamerakita-mobile',
                ['*'],
                now()->addMinutes((int) config('mobile.token_minutes', 10080))
            );

            return [$token->plainTextToken, $user->fresh()];
        }, 3);

        return response()->json([
            'token' => $token,
            'user' => $user->only(self::PROFILE_FIELDS),
        ]);
    }

    public function login(Request $request)
    {
        $data = $request->validate(['email' => 'required|email|max:254', 'password' => 'required|string|max:255']);
        $user = User::query()->where('email', strtolower($data['email']))->first();
        abort_unless($user && $user->active && Hash::check($data['password'], $user->password), 401, 'Email atau kata sandi salah.');

        $token = DB::transaction(function () use ($user) {
            $account = User::whereKey($user->id)->lockForUpdate()->first();
            abort_unless($account?->active && $account->password === $user->password, 401, 'Email atau kata sandi salah.');

            return $account->createToken('kamerakita-mobile', ['*'], now()->addMinutes(config('mobile.token_minutes')));
        }, 3);

        return response()->json(['token' => $token->plainTextToken, 'user' => $user->only(self::PROFILE_FIELDS)]);
    }

    public function me(Request $request)
    {
        return response()->json(['user' => $request->user()->only(self::PROFILE_FIELDS)]);
    }

    public function updateMe(Request $request)
    {
        $allowed = ['name', 'height_cm', 'country_code', 'country', 'region', 'workplace_type', 'recorder_role'];
        if (! $request->hasAny($allowed)) {
            throw ValidationException::withMessages([
                'profile' => 'Isi data profil yang ingin diperbarui.',
            ]);
        }

        $input = $request->only($allowed);
        foreach (['name', 'country_code', 'country', 'region', 'workplace_type', 'recorder_role'] as $strField) {
            if (array_key_exists($strField, $input) && is_string($input[$strField])) {
                $input[$strField] = trim($input[$strField]);
            }
        }
        if (isset($input['country_code']) && is_string($input['country_code'])) {
            $input['country_code'] = strtoupper($input['country_code']);
        }

        $validated = Validator::make($input, [
            'name' => ['sometimes', 'required', 'string', 'max:120'],
            'height_cm' => ['sometimes', 'nullable', 'integer', 'between:50,250'],
            'country_code' => ['sometimes', 'nullable', 'string', 'max:4'],
            'country' => ['sometimes', 'nullable', 'string', 'max:120'],
            'region' => ['sometimes', 'nullable', 'string', 'max:120'],
            'workplace_type' => ['sometimes', 'nullable', 'string', 'max:120'],
            'recorder_role' => ['sometimes', 'nullable', 'string', 'max:120'],
        ])->validate();

        $user = $request->user();
        $user->update($validated);

        return response()->json(['user' => $user->fresh()->only(self::PROFILE_FIELDS)]);
    }

    public function logout(Request $request)
    {
        $token = $request->user()->currentAccessToken();
        abort_unless($token instanceof PersonalAccessToken, 401);
        $token->delete();

        return response()->noContent();
    }
}
