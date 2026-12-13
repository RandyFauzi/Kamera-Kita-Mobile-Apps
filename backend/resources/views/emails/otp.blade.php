<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <title>Kode Verifikasi KameraKita</title>
</head>
<body style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; background: #f8fafc; color: #0f172a; padding: 24px;">
    <div style="max-width: 480px; margin: 0 auto; background: #ffffff; border: 1px solid #e2e8f0; border-radius: 16px; padding: 28px;">
        <h2 style="margin: 0 0 12px; font-size: 20px; color: #0284c7;">KameraKita AI</h2>
        <p style="margin: 0 0 18px; font-size: 14px; line-height: 1.5; color: #334155;">
            Gunakan kode OTP sekali pakai berikut untuk masuk atau mendaftar di aplikasi KameraKita Mobile:
        </p>
        <div style="background: #f0f9ff; border: 1px solid #bae6fd; border-radius: 12px; padding: 16px; text-align: center; margin-bottom: 18px;">
            <span style="font-size: 30px; font-weight: 800; letter-spacing: 6px; color: #0f172a;">{{ $code }}</span>
        </div>
        <p style="margin: 0 0 8px; font-size: 13px; color: #64748b;">
            Kode ini berlaku selama <strong>{{ $expiresMinutes }} menit</strong> dan hanya dapat digunakan satu kali.
        </p>
        <p style="margin: 0; font-size: 12px; color: #94a3b8;">
            Jika Anda tidak meminta kode ini, abaikan email ini. Jangan pernah membagikan kode OTP kepada siapa pun.
        </p>
    </div>
</body>
</html>
