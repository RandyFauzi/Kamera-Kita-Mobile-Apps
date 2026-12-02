<?php

namespace Tests\Feature;

use App\Models\AdminUser;
use App\Models\Clip;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\TestCase;

class MobileAdminTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_authentication_is_separate_from_mobile(): void
    {
        $admin = $this->admin();
        $contributor = User::factory()->create(['email' => $admin->email]);
        $this->withToken($contributor->createToken('test')->plainTextToken)->get('/admin')->assertRedirect('/admin/login');
        $this->flushHeaders();
        $this->from('/admin/login')->post('/admin/login', [
            'email' => $admin->email,
            'password' => 'password',
        ])->assertSessionHasErrors('email');
        $this->post('/admin/login', [
            'email' => strtoupper($admin->email),
            'password' => 'admin-test-password',
        ])->assertRedirect('/admin');
        $this->get('/admin')->assertOk();
        $this->getJson('/api/mobile/me')->assertUnauthorized();
        $this->post('/admin/logout')->assertRedirect('/admin/login');
        $this->get('/admin')->assertRedirect('/admin/login');
    }

    public function test_old_archive_is_indexed_idempotently_and_qc_belongs_to_selected_revision(): void
    {
        [$clip, $original, $narrated] = $this->indexLegacyArchive();
        $this->artisan('mobile:clips-index')->assertSuccessful();
        $this->assertDatabaseCount('clips', 1);
        $this->assertDatabaseCount('clip_revisions', 2);

        $this->actingAs($this->admin('reviewer'), 'admin');
        $this->get('/admin')->assertOk()->assertSee('Antrean QC')->assertSee('Data tes');
        $this->get('/admin/rekaman?q=operator&status=pending&narrated=1')->assertOk()->assertSee('Perakitan sintetis');
        $this->get('/admin/rekaman?q=nomatch')->assertOk()->assertSee('Tidak ada rekaman');
        $this->get('/admin/rekaman?status=approved&narrated=0')->assertOk()->assertSee('Tidak ada rekaman');
        $active = route('admin.clips.show', $clip);
        $old = route('admin.clips.show', ['clip' => $clip, 'revisi' => $original]);
        $this->get($active)->assertOk()->assertSee('CSV IMU')->assertSee('Valid')->assertSee('dokumen tersedia');
        $this->get($old)->assertOk()->assertSee('Video asli');
        $this->from($old)->post(route('admin.clips.review', [$clip, $original]), ['decision' => 'revision_requested'])
            ->assertRedirect($old)->assertSessionHasErrors('reason');
        $this->post(route('admin.clips.review', [$clip, $original]), ['decision' => 'approved'])->assertRedirect($old);
        $this->get($old)->assertOk()->assertSee('Lulus');
        $this->get($active)->assertOk()->assertSee('Menunggu QC')->assertSee('Belum ada keputusan');
        $this->get(route('admin.clips.artifact', [$clip, $narrated, 'narration']), ['Range' => 'bytes=0-3'])
            ->assertStatus(206)->assertHeader('Content-Range', 'bytes 0-3/9');
        $this->get(route('admin.clips.artifact', [$clip, $narrated, 'imu']))->assertDownload('imu.csv');
        $this->get(route('admin.clips.artifact', [$clip, $narrated, 'manifest']))->assertNotFound();

        $this->artisan('mobile:clips-index')->assertSuccessful();
        $this->assertDatabaseCount('qc_reviews', 1);
        $this->assertDatabaseHas('audit_events', ['action' => 'qc.recorded']);
        $this->post(route('admin.clips.review', [$clip, $narrated]), [
            'decision' => 'revision_requested', 'reason' => 'Tambahkan konteks pekerjaan.',
        ])->assertRedirect();
        $this->get('/admin/rekaman?status=revision_requested')->assertOk()->assertSee('Perakitan sintetis');
    }

    public function test_media_consent_and_qc_require_the_correct_admin_role_and_revision(): void
    {
        [$clip, $original, $narrated, $consent] = $this->indexLegacyArchive();
        $video = route('admin.clips.artifact', [$clip, $narrated, 'narration']);
        $document = route('admin.clips.artifact', [$clip, $narrated, $consent]);
        $qc = route('admin.clips.review', [$clip, $narrated]);

        $this->get($video)->assertRedirect('/admin/login');
        $this->get($document)->assertRedirect('/admin/login');
        $this->post($qc, ['decision' => 'approved'])->assertRedirect('/admin/login');

        $this->actingAs($this->admin('observer'), 'admin');
        $this->get(route('admin.clips.show', $clip))->assertOk()->assertDontSee($document, false);
        $this->get($video)->assertForbidden();
        $this->get($document)->assertForbidden();
        $this->post($qc, ['decision' => 'approved'])->assertForbidden();
        $this->get('/admin/kontributor')->assertForbidden();

        $this->actingAs($this->admin('reviewer'), 'admin');
        $this->get($document)->assertDownload($consent);
        $this->get(route('admin.clips.artifact', [$clip, $original, $consent]))->assertNotFound();
        $this->get(route('admin.clips.artifact', [$clip, str_repeat('f', 64), 'original']))->assertNotFound();
        $this->assertDatabaseCount('qc_reviews', 0);
    }

    public function test_admin_manages_pilot_accounts_and_revokes_tokens(): void
    {
        $this->actingAs($this->admin(), 'admin');
        $this->post('/admin/kontributor', [
            'name' => 'Pilot Operator',
            'email' => 'Operator@example.test',
            'password' => 'safe-pilot-password',
            'password_confirmation' => 'safe-pilot-password',
        ])->assertRedirect('/admin/kontributor');
        $account = User::where('email', 'operator@example.test')->firstOrFail();
        $account->createToken('test');
        $this->get('/admin/kontributor')->assertOk()->assertSee($account->email)->assertDontSee($account->password);

        $this->patch('/admin/kontributor/'.$account->id, ['active' => 0])->assertRedirect();
        $this->assertFalse($account->fresh()->active);
        $this->assertSame(0, $account->tokens()->count());
        $this->patch('/admin/kontributor/'.$account->id, ['active' => 1])->assertRedirect();
        $this->assertTrue($account->fresh()->active);
        $this->assertDatabaseCount('audit_events', 3);
    }

    private function admin(string $role = 'administrator'): AdminUser
    {
        return AdminUser::create([
            'email' => "$role@example.test",
            'password' => 'admin-test-password',
            'role' => $role,
        ]);
    }

    private function indexLegacyArchive(): array
    {
        $disk = Storage::fake('local');
        $owner = User::factory()->create(['name' => 'Operator Lama']);
        $uuid = (string) Str::uuid();
        $base = "clips/{$owner->id}/$uuid";
        $original = hash('sha256', 'original');
        $narrated = hash('sha256', 'narrated');
        $videoHash = hash('sha256', 'narration');
        $consent = hash('sha256', 'consent').'.pdf';
        $disk->put("$base/source/video.mp4", 'original');
        $disk->put("$base/source/imu.csv", "timestamp,sensor,x,y,z\n10,ACCEL,0,0,9.81\n11,GYRO,0,0,0\n");
        $disk->put("$base/narrations/$videoHash.mp4", 'narration');
        foreach ([$original, $narrated] as $hash) {
            $disk->put("$base/revisions/$hash/metadata.json", json_encode([
                'task_name' => 'Perakitan sintetis', 'narrated' => $hash === $narrated,
            ], JSON_THROW_ON_ERROR));
            $disk->put("$base/revisions/$hash/inspection.json", '{"sensor":"reported"}');
            $disk->put("$base/revisions/$hash/review.json", '{}');
        }
        $disk->put("$base/revisions/$narrated/media.json", json_encode([
            'video' => "narrations/$videoHash.mp4", 'sha256' => $videoHash,
        ], JSON_THROW_ON_ERROR));
        $disk->put("$base/revisions/$narrated/consent/$consent", 'test consent');
        $disk->put("$base/current.json", json_encode([
            'clip_id' => $uuid, 'revision' => $narrated, 'status' => 'pending_server_review',
        ], JSON_THROW_ON_ERROR));

        $this->artisan('mobile:clips-index', ['--owner' => $owner->id, '--clip' => $uuid, '--synthetic' => true])->assertSuccessful();

        return [Clip::where('uuid', $uuid)->where('synthetic', true)->firstOrFail(), $original, $narrated, $consent];
    }
}
