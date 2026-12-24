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
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\TestCase;
use ZipArchive;

class PublicTrialPortalTest extends TestCase
{
    use RefreshDatabase;

    public function test_public_trial_portal_exposes_only_approved_non_synthetic_clips_without_pii(): void
    {
        $admin = AdminUser::create([
            'email' => 'secret-admin@kamerakita.test',
            'password' => 'admin-password-1234',
            'role' => 'administrator',
        ]);

        $owner = User::factory()->create([
            'name' => 'Secret Contributor Name',
            'email' => 'secret-worker@kamerakita.test',
        ]);

        $approved = $this->seedClip($owner, $admin, 'Drawing', 'approved', false);
        $pending = $this->seedClip($owner, $admin, 'Secret Pending Task', null, false);
        $rejected = $this->seedClip($owner, $admin, 'Secret Rejected Task', 'rejected', false);
        $synthetic = $this->seedClip($owner, $admin, 'Secret Synthetic Task', 'approved', true);

        // Index works without login, has security & noindex headers, hides non-approved & PII
        $index = $this->get('/trial')
            ->assertOk()
            ->assertHeader('X-Robots-Tag', 'noindex, nofollow, noarchive')
            ->assertHeader('X-Frame-Options', 'DENY')
            ->assertHeader('X-Content-Type-Options', 'nosniff')
            ->assertSee('Drawing')
            ->assertDontSee('Secret Pending Task')
            ->assertDontSee('Secret Rejected Task')
            ->assertDontSee('Secret Synthetic Task')
            ->assertDontSee('Secret Contributor Name')
            ->assertDontSee('secret-worker@kamerakita.test')
            ->assertDontSee('secret-admin@kamerakita.test');

        // Show page works for approved clip without PII and renders R2 video player
        $this->get("/trial/{$approved->uuid}")
            ->assertOk()
            ->assertHeader('X-Robots-Tag', 'noindex, nofollow, noarchive')
            ->assertSee('Drawing')
            ->assertSee('3.3')
            ->assertSee('Download ZIP Package')
            ->assertSee('<video', false)
            ->assertDontSee('Sample video is not yet available in the archive.')
            ->assertDontSee('Secret Contributor Name')
            ->assertDontSee('secret-worker@kamerakita.test')
            ->assertDontSee('secret-admin@kamerakita.test');

        // Non-approved & synthetic clips return 404 (no existence leak)
        $this->get("/trial/{$pending->uuid}")->assertNotFound();
        $this->get("/trial/{$rejected->uuid}")->assertNotFound();
        $this->get("/trial/{$synthetic->uuid}")->assertNotFound();

        // Allowed artifact download works; consent/arbitrary paths return 404
        $this->get("/trial/{$approved->uuid}/artifact/manifest")
            ->assertOk()
            ->assertHeader('X-Robots-Tag', 'noindex, nofollow, noarchive');

        $this->get("/trial/{$approved->uuid}/artifact/imu")
            ->assertOk();

        $this->get("/trial/{$approved->uuid}/artifact/consent")
            ->assertNotFound();

        $this->get("/trial/{$pending->uuid}/artifact/manifest")
            ->assertNotFound();

        // ZIP bundle downloads cleanly and excludes consent & PII
        $zipResp = $this->get("/trial/{$approved->uuid}/zip")
            ->assertOk()
            ->assertHeader('X-Robots-Tag', 'noindex, nofollow, noarchive');

        $zipFile = $zipResp->baseResponse->getFile()->getPathname();
        $zip = new ZipArchive;
        $this->assertTrue($zip->open($zipFile) === true);
        $this->assertNotFalse($zip->locateName('manifest.json'));
        $this->assertNotFalse($zip->locateName('imu.csv'));
        $this->assertNotFalse($zip->locateName('DATASET_DATASHEET.md'));
        $metaInside = $zip->getFromName('metadata.json');
        $this->assertIsString($metaInside);
        $this->assertStringNotContainsString('secret-worker@kamerakita.test', $metaInside);
        $this->assertFalse($zip->locateName('consent/private.pdf'));
        $zip->close();
    }

    private function seedClip(User $owner, AdminUser $admin, string $taskName, ?string $decision, bool $synthetic): Clip
    {
        $uuid = (string) Str::uuid();
        $hash = hash('sha256', $uuid);

        $clip = Clip::create([
            'user_id' => $owner->id,
            'uuid' => $uuid,
            'active_hash' => $hash,
            'synthetic' => $synthetic,
            'received_at' => now(),
        ]);

        $revision = ClipRevision::create([
            'clip_id' => $clip->id,
            'hash' => $hash,
            'task_name' => $taskName,
            'narrated' => false,
            'imu_status' => 'valid',
        ]);

        ClipAsset::create([
            'clip_revision_id' => $revision->id,
            'asset_type' => 'video',
            'storage_disk' => 'r2',
            'object_key' => "clips/{$owner->id}/{$uuid}/video.mp4",
            'size_bytes' => 20480,
            'sha256' => $hash,
            'created_at' => now(),
        ]);

        if ($decision !== null) {
            QcReview::create([
                'clip_revision_id' => $revision->id,
                'admin_user_id' => $admin->id,
                'decision' => $decision,
                'reason' => $decision === 'approved' ? null : 'Needs work',
                'created_at' => now(),
            ]);
        }

        $base = Storage::disk('local')->path("clips/{$owner->id}/{$uuid}");
        File::ensureDirectoryExists("{$base}/source");
        File::ensureDirectoryExists("{$base}/revisions/{$hash}/consent");
        File::put("{$base}/source/imu.csv", "timestamp_ns,sensor,x,y,z\n1,ACCEL,0,0,9.8\n");
        File::put("{$base}/source/manifest.json", json_encode([
            'schema_version' => '3.3',
            'quality' => ['hand_in_frame_ratio' => 0.85, 'face_pii_detected' => false, 'blur_score_mean' => 112.4],
        ]));
        File::put("{$base}/revisions/{$hash}/metadata.json", json_encode([
            'category' => 'Hobbies and arts',
            'device' => 'iPhone 15 Pro',
            'email' => $owner->email,
            'owner_name' => $owner->name,
        ]));
        File::put("{$base}/revisions/{$hash}/inspection.json", json_encode(['fps' => 30]));
        File::put("{$base}/revisions/{$hash}/review.json", json_encode(['local_result' => 'Siap diunggah']));
        File::put("{$base}/revisions/{$hash}/consent/private.pdf", 'secret consent');

        return $clip;
    }
}
