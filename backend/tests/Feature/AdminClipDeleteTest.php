<?php

namespace Tests\Feature;

use App\Models\AdminUser;
use App\Models\Clip;
use App\Models\ClipAsset;
use App\Models\ClipRevision;
use App\Models\QcReview;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\TestCase;

class AdminClipDeleteTest extends TestCase
{
    use RefreshDatabase;

    public function test_only_administrator_can_delete_clips_from_r2_local_and_db(): void
    {
        config([
            'filesystems.disks.r2.key' => 'test-r2-key',
            'filesystems.disks.r2.secret' => 'test-r2-secret',
            'filesystems.disks.r2.bucket' => 'kamerakita-videos',
            'filesystems.disks.r2.endpoint' => 'https://example-account.r2.cloudflarestorage.com',
            'filesystems.disks.r2.region' => 'auto',
        ]);

        Http::fake([
            'https://example-account.r2.cloudflarestorage.com/*' => Http::response('', 204),
        ]);

        $admin = AdminUser::create([
            'email' => 'admin@kamerakita.test',
            'password' => 'admin-password-1234',
            'role' => 'administrator',
        ]);
        $reviewer = AdminUser::create([
            'email' => 'reviewer@kamerakita.test',
            'password' => 'reviewer-password-1234',
            'role' => 'reviewer',
        ]);
        $owner = User::factory()->create();

        [$clipA, $localDirA, $r2KeyA] = $this->seedClipWithAssets($owner, $admin);
        [$clipB, $localDirB, $r2KeyB] = $this->seedClipWithAssets($owner, $admin);
        [$clipC, $localDirC, $r2KeyC] = $this->seedClipWithAssets($owner, $admin);

        // Reviewer cannot delete single or bulk
        $this->actingAs($reviewer, 'admin')
            ->delete(route('admin.clips.destroy', $clipA))
            ->assertForbidden();

        $this->actingAs($reviewer, 'admin')
            ->post(route('admin.clips.bulk-delete'), ['clip_ids' => [$clipB->id]])
            ->assertForbidden();

        // Administrator single delete removes DB, local archive, and R2 object
        $this->actingAs($admin, 'admin')
            ->delete(route('admin.clips.destroy', $clipA))
            ->assertRedirect(route('admin.clips'));

        $this->assertDatabaseMissing('clips', ['id' => $clipA->id]);
        $this->assertDatabaseMissing('clip_revisions', ['clip_id' => $clipA->id]);
        $this->assertDatabaseMissing('clip_assets', ['object_key' => $r2KeyA]);
        $this->assertFalse(File::isDirectory($localDirA));
        $this->assertDatabaseHas('audit_events', [
            'action' => 'clip.deleted',
            'subject_type' => 'clip',
            'subject_id' => $clipA->id,
        ]);

        Http::assertSent(fn ($req) => $req->method() === 'DELETE' && str_contains($req->url(), $r2KeyA));

        // Administrator bulk delete removes clipB and clipC
        $this->actingAs($admin, 'admin')
            ->post(route('admin.clips.bulk-delete'), ['clip_ids' => [$clipB->id, $clipC->id]])
            ->assertRedirect(route('admin.clips'));

        $this->assertDatabaseMissing('clips', ['id' => $clipB->id]);
        $this->assertDatabaseMissing('clips', ['id' => $clipC->id]);
        $this->assertFalse(File::isDirectory($localDirB));
        $this->assertFalse(File::isDirectory($localDirC));

        Http::assertSent(fn ($req) => $req->method() === 'DELETE' && str_contains($req->url(), $r2KeyB));
        Http::assertSent(fn ($req) => $req->method() === 'DELETE' && str_contains($req->url(), $r2KeyC));
    }

    /**
     * @return array{0: Clip, 1: string, 2: string}
     */
    private function seedClipWithAssets(User $owner, AdminUser $reviewer): array
    {
        $uuid = (string) Str::uuid();
        $hash = hash('sha256', $uuid);

        $clip = Clip::create([
            'user_id' => $owner->id,
            'uuid' => $uuid,
            'active_hash' => $hash,
            'synthetic' => false,
            'received_at' => now(),
        ]);

        $revision = ClipRevision::create([
            'clip_id' => $clip->id,
            'hash' => $hash,
            'task_name' => 'Woodworking',
            'narrated' => false,
            'imu_status' => 'valid',
        ]);

        QcReview::create([
            'clip_revision_id' => $revision->id,
            'admin_user_id' => $reviewer->id,
            'decision' => 'approved',
            'reason' => null,
            'created_at' => now(),
        ]);

        $r2Key = "clips/{$owner->id}/{$uuid}/{$hash}/original.mp4";
        ClipAsset::create([
            'clip_revision_id' => $revision->id,
            'asset_type' => 'original_video',
            'storage_disk' => 'r2',
            'object_key' => $r2Key,
            'size_bytes' => 10240,
            'sha256' => $hash,
            'created_at' => now(),
        ]);

        $localDir = Storage::disk('local')->path("clips/{$owner->id}/{$uuid}");
        File::ensureDirectoryExists("{$localDir}/revisions/{$hash}");
        File::put("{$localDir}/revisions/{$hash}/metadata.json", '{}');

        return [$clip, $localDir, $r2Key];
    }
}
