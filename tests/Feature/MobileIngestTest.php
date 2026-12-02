<?php

namespace Tests\Feature;

use App\Models\User;
use App\Services\ClipIndexer;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use RuntimeException;
use Tests\TestCase;

class MobileIngestTest extends TestCase
{
    use RefreshDatabase;

    public function test_mobile_account_login_and_owner_scoped_clip_upload(): void
    {
        Storage::fake('local');
        $user = User::factory()->create(['email' => 'pilot@example.com', 'password' => 'pilot-test-password']);
        $login = $this->postJson('/api/mobile/login', ['email' => 'Pilot@example.com', 'password' => 'pilot-test-password'])->assertOk();
        $this->withToken($login->json('token'))->getJson('/api/mobile/me')->assertJsonPath('user.id', $user->id);

        $id = (string) Str::uuid();
        $url = '/api/mobile/skilled-trade/clips';
        $send = function (string $imu, bool $narrated = false) use ($id, $url) {
            return $this->postJson($url.($narrated ? '/narrated' : ''), [
                'clip_id' => $id,
                'metadata' => json_encode([
                    'task_name' => 'Woodworking', 'category' => 'Repairs and DIY', 'country' => 'Indonesia',
                    'workplace_type' => 'Workshop', 'recorder_role' => 'Carpenter', 'device' => 'Android',
                    'resolution' => '1920x1080', 'fps' => 30, 'duration' => 300, 'narrated' => $narrated,
                ]),
                'video' => UploadedFile::fake()->createWithContent('source.mp4', 'source')->mimeType('video/mp4'),
                'sensor' => UploadedFile::fake()->createWithContent('imu.csv', $imu)->mimeType('text/csv'),
                'inspection' => '{"container":"video/mp4"}',
                'review' => '{}',
                ...($narrated ? ['narration_video' => UploadedFile::fake()->createWithContent('voice.mp4', 'narrated')->mimeType('video/mp4')] : []),
            ]);
        };
        $header = "timestamp,sensor,x,y,z\n";
        $send($header."10,ACCEL,0,0,9.8\n")->assertUnprocessable();
        $imu = $header."10,ACCEL,0,0,9.8\n11,GYRO,0,0,0\n";
        $first = $send($imu)->assertOk()->assertJsonPath('status', 'pending_server_review');
        $send($imu)->assertOk()->assertJsonPath('revision', $first->json('revision'));

        $this->mock(ClipIndexer::class)->shouldReceive('sync')->once()->andThrow(new RuntimeException('Index unavailable'));
        $voice = $send($imu, true)->assertOk();
        $this->app->forgetInstance(ClipIndexer::class);
        $this->assertNotSame($first->json('revision'), $voice->json('revision'));
        $this->getJson("$url/$id")->assertOk()->assertJsonPath('revision', $voice->json('revision'));
        $this->assertDatabaseHas('clips', ['uuid' => $id, 'active_hash' => $first->json('revision')]);

        $this->artisan('mobile:clips-index')->assertSuccessful();
        $this->assertDatabaseHas('clips', ['user_id' => $user->id, 'uuid' => $id, 'active_hash' => $voice->json('revision')]);
        $this->assertDatabaseCount('clip_revisions', 2);
        $this->assertDatabaseHas('clip_revisions', ['hash' => $voice->json('revision'), 'narrated' => true, 'imu_status' => 'valid']);
        $base = "clips/$user->id/$id";
        $this->assertSame($imu, Storage::disk('local')->get("$base/source/imu.csv"));
        $this->assertSame('source', Storage::disk('local')->get("$base/source/video.mp4"));
        Storage::disk('local')->assertExists("$base/narrations/".hash('sha256', 'narrated').'.mp4');

        $other = User::factory()->create();
        $this->app['auth']->forgetGuards();
        $this->withToken($other->createToken('test')->plainTextToken)->getJson("$url/$id")->assertNotFound();

        $this->app['auth']->forgetGuards();
        $user->update(['active' => false]);
        $this->withToken($login->json('token'))->getJson('/api/mobile/me')->assertForbidden();
    }
}
