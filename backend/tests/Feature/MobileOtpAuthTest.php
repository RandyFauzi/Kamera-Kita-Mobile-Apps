<?php

namespace Tests\Feature;

use App\Mail\EmailOtpMail;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Mail;
use Tests\TestCase;

class MobileOtpAuthTest extends TestCase
{
    use RefreshDatabase;

    public function test_new_user_can_register_and_update_profile_via_email_otp(): void
    {
        Mail::fake();

        $sendRes = $this->postJson('/api/mobile/auth/otp/send', [
            'email' => 'baru@kamerakita.com',
        ]);
        $sendRes->assertOk()->assertJson([
            'sent' => true,
            'requires_name' => true,
        ]);

        $sentCode = null;
        Mail::assertSent(EmailOtpMail::class, function (EmailOtpMail $mail) use (&$sentCode): bool {
            $sentCode = $mail->code;
            return $mail->hasTo('baru@kamerakita.com');
        });
        $this->assertNotNull($sentCode);
        $this->assertSame(6, strlen($sentCode));

        // Cooldown prevents immediate resend
        $this->postJson('/api/mobile/auth/otp/send', [
            'email' => 'baru@kamerakita.com',
        ])->assertStatus(429);

        // Verify OTP creates user and returns token
        $verifyRes = $this->postJson('/api/mobile/auth/otp/verify', [
            'email' => 'baru@kamerakita.com',
            'code' => $sentCode,
            'name' => 'Budi Santoso',
        ]);
        $verifyRes->assertOk()->assertJsonStructure(['token', 'user' => ['id', 'name', 'email']]);

        $token = $verifyRes->json('token');
        $this->assertDatabaseHas('users', [
            'email' => 'baru@kamerakita.com',
            'name' => 'Budi Santoso',
        ]);

        // Contributor profile metadata persists via PATCH /mobile/me
        $this->withHeader('Authorization', "Bearer $token")
            ->patchJson('/api/mobile/me', [
                'country_code' => 'id',
                'country' => 'Indonesia',
                'region' => '',
                'workplace_type' => 'Bengkel',
                'recorder_role' => 'Mekanik',
            ])
            ->assertOk()
            ->assertJsonPath('user.country_code', 'ID')
            ->assertJsonPath('user.workplace_type', 'Bengkel');
    }

    public function test_otp_locks_after_five_wrong_attempts(): void
    {
        Mail::fake();
        User::factory()->create([
            'email' => 'lama@kamerakita.com',
            'active' => true,
        ]);

        $this->postJson('/api/mobile/auth/otp/send', [
            'email' => 'lama@kamerakita.com',
        ])->assertOk()->assertJson(['requires_name' => false]);

        $sentCode = null;
        Mail::assertSent(EmailOtpMail::class, function (EmailOtpMail $mail) use (&$sentCode): bool {
            $sentCode = $mail->code;
            return true;
        });
        $wrongCode = $sentCode === '000000' ? '111111' : '000000';

        for ($i = 0; $i < 5; $i++) {
            $this->postJson('/api/mobile/auth/otp/verify', [
                'email' => 'lama@kamerakita.com',
                'code' => $wrongCode,
            ])->assertStatus(422);
        }

        // 6th attempt even with right code is rejected because OTP was invalidated
        $this->postJson('/api/mobile/auth/otp/verify', [
            'email' => 'lama@kamerakita.com',
            'code' => $sentCode,
        ])->assertStatus(422);
    }
}
