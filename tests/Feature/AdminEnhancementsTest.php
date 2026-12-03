<?php

namespace Tests\Feature;

use App\Models\AdminUser;
use App\Models\Clip;
use App\Models\SupportMessage;
use App\Models\User;
use App\Services\ClipIndexer;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\TestCase;

class AdminEnhancementsTest extends TestCase
{
    use RefreshDatabase;

    public function test_advanced_filters_csv_export_and_zip_bundle(): void
    {
        Storage::fake('local');
        $admin = AdminUser::create(['email' => 'admin@example.test', 'password' => 'admin-test-password', 'role' => 'administrator']);
        $observer = AdminUser::create(['email' => 'observer@example.test', 'password' => 'observer-test-password', 'role' => 'observer']);
        $userA = User::factory()->create(['name' => 'Budi Santoso']);
        $userB = User::factory()->create(['name' => 'Siti Aminah']);

        $uuidA = (string) Str::uuid();
        $uuidB = (string) Str::uuid();
        $hashA = hash('sha256', 'rev-a');
        $hashB = hash('sha256', 'rev-b');

        $baseA = Storage::disk('local')->path("clips/{$userA->id}/$uuidA");
        @mkdir("$baseA/source", 0777, true);
        @mkdir("$baseA/revisions/$hashA", 0777, true);
        file_put_contents("$baseA/source/video.mp4", 'fake-mp4');
        file_put_contents("$baseA/source/imu.csv", "timestamp,sensor,x,y,z\n10,ACCEL,0,0,9.8\n11,GYRO,0,0,0\n");
        file_put_contents("$baseA/revisions/$hashA/metadata.json", json_encode(['task_name' => 'Woodworking', 'narrated' => false]));
        file_put_contents("$baseA/revisions/$hashA/inspection.json", '{}');
        file_put_contents("$baseA/revisions/$hashA/review.json", '{}');
        file_put_contents("$baseA/current.json", json_encode(['clip_id' => $uuidA, 'revision' => $hashA]));

        $baseB = Storage::disk('local')->path("clips/{$userB->id}/$uuidB");
        @mkdir("$baseB/source", 0777, true);
        @mkdir("$baseB/revisions/$hashB", 0777, true);
        file_put_contents("$baseB/source/video.mp4", 'fake-mp4-b');
        file_put_contents("$baseB/source/imu.csv", "bad-header\n");
        file_put_contents("$baseB/revisions/$hashB/metadata.json", json_encode(['task_name' => '=SUM(1,2) Soldering', 'narrated' => false]));
        file_put_contents("$baseB/revisions/$hashB/inspection.json", '{}');
        file_put_contents("$baseB/revisions/$hashB/review.json", '{}');
        file_put_contents("$baseB/current.json", json_encode(['clip_id' => $uuidB, 'revision' => $hashB]));

        $indexer = app(ClipIndexer::class);
        $indexer->sync($userA->id, $uuidA);
        $indexer->sync($userB->id, $uuidB, null, true);

        $clipA = Clip::where('uuid', $uuidA)->firstOrFail();

        $this->actingAs($admin, 'admin')
            ->get(route('admin.clips', ['imu' => 'valid', 'contributor' => $userA->id, 'synthetic' => '0']))
            ->assertOk()
            ->assertSee('Woodworking')
            ->assertDontSee('Soldering');

        $csvResponse = $this->actingAs($admin, 'admin')
            ->get(route('admin.clips.export', ['imu' => 'invalid']))
            ->assertOk()
            ->assertHeader('Content-Type', 'text/csv; charset=UTF-8');

        $csvContent = $csvResponse->streamedContent();
        $this->assertStringContainsString("'=SUM(1,2) Soldering", $csvContent);
        $this->assertStringNotContainsString('Woodworking', $csvContent);

        $this->actingAs($admin, 'admin')
            ->get(route('admin.clips.bundle', [$clipA, $hashA]))
            ->assertOk()
            ->assertHeader('Content-Type', 'application/zip');

        $this->actingAs($observer, 'admin')
            ->get(route('admin.clips.bundle', [$clipA, $hashA]))
            ->assertForbidden();

        $clipB = Clip::where('uuid', $uuidB)->firstOrFail();
        $this->actingAs($observer, 'admin')
            ->post(route('admin.clips.bulk-review'), [
                'clip_ids' => [$clipA->id, $clipB->id],
                'decision' => 'approved',
            ])
            ->assertForbidden();

        $this->actingAs($admin, 'admin')
            ->post(route('admin.clips.bulk-review'), [
                'clip_ids' => [$clipA->id, $clipB->id],
                'decision' => 'approved',
            ])
            ->assertRedirect(route('admin.clips'));

        $this->assertDatabaseCount('qc_reviews', 2);
    }

    public function test_support_inbox_and_audit_log_respect_roles(): void
    {
        $admin = AdminUser::create(['email' => 'admin@example.test', 'password' => 'admin-test-password', 'role' => 'administrator']);
        $observer = AdminUser::create(['email' => 'observer@example.test', 'password' => 'observer-test-password', 'role' => 'observer']);
        $contributor = User::factory()->create(['name' => 'Kontributor Support']);

        SupportMessage::create([
            'user_id' => $contributor->id,
            'sender' => 'user',
            'message' => 'Butuh bantuan kalibrasi IMU',
        ]);

        $this->actingAs($observer, 'admin')
            ->get(route('admin.support'))
            ->assertOk()
            ->assertSee('Butuh bantuan kalibrasi IMU');

        $this->actingAs($observer, 'admin')
            ->post(route('admin.support.reply', $contributor), ['message' => 'Tidak boleh'])
            ->assertForbidden();

        $this->actingAs($observer, 'admin')
            ->get(route('admin.audit'))
            ->assertForbidden();

        $this->actingAs($admin, 'admin')
            ->post(route('admin.support.reply', $contributor), ['message' => 'Silakan letakkan ponsel di meja datar.'])
            ->assertRedirect(route('admin.support', ['user' => $contributor->id]));

        $this->assertDatabaseHas('support_messages', [
            'user_id' => $contributor->id,
            'sender' => 'admin',
            'message' => 'Silakan letakkan ponsel di meja datar.',
        ]);

        $this->actingAs($admin, 'admin')
            ->get(route('admin.audit'))
            ->assertOk()
            ->assertSee('support.replied');
    }

    public function test_contributor_worker_roles_and_filtering(): void
    {
        $admin = AdminUser::create(['email' => 'admin@example.test', 'password' => 'admin-test-password', 'role' => 'administrator']);

        $this->actingAs($admin, 'admin')->post(route('admin.contributors.store'), [
            'name' => 'Sari Household',
            'email' => 'sari@example.test',
            'role' => 'worker_household',
            'password' => 'strong-pass-1234',
            'password_confirmation' => 'strong-pass-1234',
        ])->assertRedirect(route('admin.contributors'));

        $this->actingAs($admin, 'admin')->post(route('admin.contributors.store'), [
            'name' => 'Budi Industrial',
            'email' => 'budi@example.test',
            'role' => 'worker_industrial',
            'password' => 'strong-pass-1234',
            'password_confirmation' => 'strong-pass-1234',
        ])->assertRedirect(route('admin.contributors'));

        $this->actingAs($admin, 'admin')
            ->get(route('admin.contributors', ['role' => 'worker_household']))
            ->assertOk()
            ->assertSee('Sari Household')
            ->assertDontSee('Budi Industrial');

        $this->assertDatabaseHas('users', ['email' => 'sari@example.test', 'role' => 'worker_household']);
        $this->assertDatabaseHas('users', ['email' => 'budi@example.test', 'role' => 'worker_industrial']);
    }
}
