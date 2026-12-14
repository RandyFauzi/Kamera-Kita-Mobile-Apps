<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class MobileSettingsAndTasksTest extends TestCase
{
    use RefreshDatabase;

    public function test_task_catalog_endpoint_returns_structured_tasks(): void
    {
        $this->getJson('/api/mobile/skilled-trade/tasks')
            ->assertOk()
            ->assertJsonStructure([
                'data' => [
                    '*' => [
                        'id',
                        'task_name',
                        'category',
                        'estimated_minutes',
                        'max_duration_minutes',
                        'team_name',
                        'steps',
                        'donts',
                    ],
                ],
            ])
            ->assertJsonFragment(['task_name' => 'Woodworking']);
    }

    public function test_preferences_endpoints_require_auth_and_persist_per_user(): void
    {
        $this->getJson('/api/mobile/preferences/language')->assertUnauthorized();
        $this->patchJson('/api/mobile/preferences/legal', ['terms_accepted' => true])->assertUnauthorized();
        $this->patchJson('/api/mobile/preferences/notifications', ['sms_urgent_alerts' => true])->assertUnauthorized();

        $user = User::factory()->create();
        $other = User::factory()->create();

        $this->withToken($user->createToken('test')->plainTextToken)
            ->patchJson('/api/mobile/preferences/language', ['language' => 'en'])
            ->assertOk()
            ->assertJsonPath('language', 'en');

        $this->patchJson('/api/mobile/preferences/language', ['language' => 'invalid-123'])
            ->assertUnprocessable();

        $this->patchJson('/api/mobile/preferences/legal', [
            'terms_accepted' => true,
            'consent_video_and_imu' => true,
            'consent_audio_narration' => true,
            'consent_ai_dataset' => false,
        ])->assertOk()
            ->assertJsonPath('terms_accepted', true)
            ->assertJsonPath('data.consent_video_and_imu', true);

        $this->patchJson('/api/mobile/preferences/notifications', [
            'sms_urgent_alerts' => true,
            'push_task_and_qc' => false,
        ])->assertOk()
            ->assertJsonPath('sms_urgent_alerts', true)
            ->assertJsonPath('push_task_and_qc', false);

        $this->app['auth']->forgetGuards();
        $this->withToken($other->createToken('test')->plainTextToken)
            ->getJson('/api/mobile/preferences/language')
            ->assertOk()
            ->assertJsonPath('language', 'id');
    }

    public function test_support_messages_endpoint_persists_conversation(): void
    {
        $this->getJson('/api/mobile/support/messages')->assertUnauthorized();

        $user = User::factory()->create();
        $this->withToken($user->createToken('test')->plainTextToken)
            ->getJson('/api/mobile/support/messages')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.sender', 'bot');

        $this->postJson('/api/mobile/support/messages', ['message' => 'Sensor IMU gagal'])
            ->assertCreated()
            ->assertJsonStructure(['reply', 'data' => ['reply', 'user_message', 'bot_message']]);

        $this->getJson('/api/mobile/support/messages')
            ->assertOk()
            ->assertJsonCount(3, 'data')
            ->assertJsonPath('data.1.from_user', true)
            ->assertJsonPath('data.2.from_user', false);
    }
}
