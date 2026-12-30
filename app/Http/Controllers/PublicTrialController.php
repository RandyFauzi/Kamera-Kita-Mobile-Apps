<?php

namespace App\Http\Controllers;

use App\Models\Clip;
use App\Models\ClipAsset;
use App\Services\ClipArchive;
use App\Services\ClipFilename;
use App\Services\ManifestVerifier;
use App\Services\R2StorageService;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use JsonException;
use RuntimeException;
use Symfony\Component\HttpFoundation\BinaryFileResponse;
use ZipArchive;

class PublicTrialController extends Controller
{
    private const ALLOWED_ARTIFACTS = [
        'original',
        'narration',
        'imu',
        'frame_timestamps',
        'metadata',
        'manifest',
        'inspection',
        'review',
    ];

    private const PII_KEYS = [
        'email',
        'owner_email',
        'user_email',
        'phone',
        'telephone',
        'address',
        'owner_name',
        'contributor_name',
        'full_name',
        'name',
    ];

    public function index(Request $request): Response
    {
        $filters = $request->validate([
            'q' => 'nullable|string|max:120',
            'imu' => 'nullable|in:valid,invalid,unchecked',
        ]);

        $query = $this->approvedClipsQuery();

        if (! empty($filters['q'])) {
            $term = '%'.strtr(mb_strtolower($filters['q']), ['!' => '!!', '%' => '!%', '_' => '!_']).'%';
            $query->where(function (Builder $search) use ($term): void {
                $search->whereRaw("lower(clip_revisions.task_name) like ? escape '!'", [$term])
                    ->orWhereRaw("lower(clips.uuid) like ? escape '!'", [$term]);
            });
        }

        if (! empty($filters['imu'])) {
            $query->where('clip_revisions.imu_status', $filters['imu']);
        }

        $clips = $query
            ->orderByDesc('clips.received_at')
            ->orderByDesc('clips.id')
            ->paginate(18)
            ->withQueryString();

        $allApproved = $this->approvedClipsQuery();
        $stats = [
            'total' => (clone $allApproved)->count(),
            'imu_valid' => (clone $allApproved)->where('clip_revisions.imu_status', 'valid')->count(),
            'narrated' => (clone $allApproved)->where('clip_revisions.narrated', true)->count(),
        ];

        return $this->withSecurityHeaders(
            response()->view('trial.index', compact('clips', 'filters', 'stats'))
        );
    }

    public function show(string $uuid, ClipArchive $archive, ManifestVerifier $verifier): Response
    {
        $clip = $this->findApprovedClipOrFail($uuid);
        $revision = $clip->revisions()->where('hash', $clip->active_hash)->firstOrFail();
        $base = $archive->base($clip->user_id, $clip->uuid);

        $documents = [];
        foreach (['metadata', 'inspection', 'review'] as $name) {
            try {
                $documents[$name] = $this->stripPii($archive->json($base, "revisions/{$revision->hash}/$name.json"));
            } catch (JsonException|RuntimeException) {
                $documents[$name] = null;
            }
        }

        $manifest = null;
        try {
            $manifest = $this->stripPii($archive->json($base, 'source/manifest.json'));
        } catch (JsonException|RuntimeException) {
            $manifest = null;
        }

        $r2Types = ClipAsset::query()
            ->where('clip_revision_id', $revision->id)
            ->where('storage_disk', 'r2')
            ->pluck('asset_type')
            ->all();

        $hasOriginal = $archive->file($base, 'source/video.mp4') !== null
            || in_array('video', $r2Types, true)
            || in_array('original_video', $r2Types, true);

        $hasNarration = false;
        if ($revision->narrated) {
            $hasNarration = in_array('narration_video', $r2Types, true);
            if (! $hasNarration) {
                try {
                    $narrationPath = $archive->narration($base, $revision->hash);
                    $hasNarration = $narrationPath !== null && $archive->file($base, $narrationPath) !== null;
                } catch (JsonException|RuntimeException) {
                    $hasNarration = false;
                }
            }
        }

        $hasSelectedVideo = $revision->narrated ? $hasNarration : $hasOriginal;
        $hasImu = $archive->file($base, 'source/imu.csv') !== null
            || in_array('imu_csv', $r2Types, true);
        $hasFrameTimestamps = $archive->file($base, 'source/frame_timestamps.csv') !== null
            || in_array('frame_timestamps_csv', $r2Types, true);
        $hasManifest = $manifest !== null || in_array('manifest_json', $r2Types, true);
        $fileStem = ClipFilename::stem($clip, $revision, is_array($documents['metadata'] ?? null) ? $documents['metadata'] : null);
        $videoAsset = ClipAsset::query()
            ->where('clip_revision_id', $revision->id)
            ->whereIn('asset_type', ['video', 'original_video'])
            ->latest('id')
            ->first();
        $manifestVerification = $verifier->verify($manifest, $videoAsset?->sha256, (int) $clip->user_id);

        return $this->withSecurityHeaders(
            response()->view('trial.show', compact(
                'clip',
                'revision',
                'documents',
                'manifest',
                'hasOriginal',
                'hasSelectedVideo',
                'hasImu',
                'hasFrameTimestamps',
                'hasManifest',
                'fileStem',
                'videoAsset',
                'manifestVerification',
            ))
        );
    }

    public function artifact(
        Request $request,
        string $uuid,
        string $artifact,
        ClipArchive $archive,
        R2StorageService $r2,
    ): BinaryFileResponse|RedirectResponse {
        if (! in_array($artifact, self::ALLOWED_ARTIFACTS, true)) {
            abort(404);
        }

        $clip = $this->findApprovedClipOrFail($uuid);
        $revision = $clip->revisions()->where('hash', $clip->active_hash)->firstOrFail();
        $base = $archive->base($clip->user_id, $clip->uuid);
        $meta = null;
        try {
            $meta = $archive->json($base, "revisions/{$revision->hash}/metadata.json");
        } catch (JsonException|RuntimeException) {
            $meta = null;
        }
        $stem = ClipFilename::stem($clip, $revision, is_array($meta) ? $meta : null);
        $downloadFilename = ClipFilename::forArtifact($stem, $artifact);
        $forceDownload = $request->boolean('download');

        $r2AssetTypes = match ($artifact) {
            'original' => ['video', 'original_video'],
            'narration' => ['narration_video'],
            'imu' => ['imu_csv'],
            'frame_timestamps' => ['frame_timestamps_csv'],
            'manifest' => ['manifest_json'],
            default => [],
        };

        if ($r2AssetTypes !== []) {
            $r2Asset = ClipAsset::query()
                ->where('clip_revision_id', $revision->id)
                ->whereIn('asset_type', $r2AssetTypes)
                ->where('storage_disk', 'r2')
                ->first();

            if ($r2Asset !== null && $r2->isConfigured()) {
                return redirect()->away(
                    $r2->presignGetObject(
                        $r2Asset->object_key,
                        600,
                        $forceDownload ? $downloadFilename : null,
                    )
                )
                    ->header('Cache-Control', 'private, no-store')
                    ->header('X-Robots-Tag', 'noindex, nofollow, noarchive');
            }
        }

        try {
            $relative = match ($artifact) {
                'original' => 'source/video.mp4',
                'narration' => $revision->narrated ? $archive->narration($base, $revision->hash) : null,
                'imu' => 'source/imu.csv',
                'frame_timestamps' => 'source/frame_timestamps.csv',
                'manifest' => 'source/manifest.json',
                'metadata', 'inspection', 'review' => "revisions/{$revision->hash}/$artifact.json",
                default => null,
            };
        } catch (JsonException|RuntimeException) {
            abort(404);
        }

        $path = $relative !== null ? $archive->file($base, $relative) : null;
        abort_if($path === null, 404);

        $headers = [
            'X-Content-Type-Options' => 'nosniff',
            'X-Robots-Tag' => 'noindex, nofollow, noarchive',
            'Cache-Control' => 'private, no-store',
        ];
        if ($forceDownload) {
            return response()->download($path, $downloadFilename, $headers);
        }

        $mime = match ($artifact) {
            'original', 'narration' => 'video/mp4',
            'imu', 'frame_timestamps' => 'text/csv; charset=UTF-8',
            'metadata', 'manifest', 'inspection', 'review' => 'application/json; charset=UTF-8',
            default => 'application/octet-stream',
        };

        return response()->file($path, ['Content-Type' => $mime] + $headers);
    }

    public function bundle(string $uuid, ClipArchive $archive, R2StorageService $r2): BinaryFileResponse
    {
        $clip = $this->findApprovedClipOrFail($uuid);
        $revision = $clip->revisions()->where('hash', $clip->active_hash)->firstOrFail();
        $base = $archive->base($clip->user_id, $clip->uuid);
        $meta = null;
        try {
            $meta = $archive->json($base, "revisions/{$revision->hash}/metadata.json");
        } catch (JsonException|RuntimeException) {
            $meta = null;
        }
        $stem = ClipFilename::stem($clip, $revision, is_array($meta) ? $meta : null);

        $tempPath = tempnam(sys_get_temp_dir(), 'kk_trial_');
        if ($tempPath === false) {
            abort(500, 'Gagal menyiapkan berkas arsip sementara.');
        }

        $zip = new ZipArchive;
        if ($zip->open($tempPath, ZipArchive::OVERWRITE) !== true) {
            @unlink($tempPath);
            abort(500, 'Gagal membuat arsip ZIP.');
        }

        $entries = [
            'source/video.mp4' => ClipFilename::forArtifact($stem, 'original'),
            'source/imu.csv' => 'imu.csv',
            'source/frame_timestamps.csv' => 'frame_timestamps.csv',
            'source/manifest.json' => 'manifest.json',
            "revisions/{$revision->hash}/inspection.json" => 'inspection.json',
            "revisions/{$revision->hash}/review.json" => 'review.json',
        ];

        if ($revision->narrated) {
            try {
                $narration = $archive->narration($base, $revision->hash);
                if ($narration !== null) {
                    $entries[$narration] = ClipFilename::forArtifact($stem, 'narration');
                }
            } catch (JsonException|RuntimeException) {
                // Skip unavailable narration
            }
        }

        $added = 0;
        foreach ($entries as $relative => $zipName) {
            $path = $archive->file($base, $relative);
            if ($path !== null && $zip->addFile($path, $zipName)) {
                $added++;
            }
        }

        // Sanitized metadata.json without contributor PII
        if (is_array($meta)) {
            $cleanMeta = $this->stripPii($meta);
            if ($zip->addFromString('metadata.json', json_encode($cleanMeta, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE))) {
                $added++;
            }
        }

        $datasheet = implode("\n", [
            '# KameraKita Trial Sample Datasheet',
            '',
            "- **Clip UUID:** `{$clip->uuid}`",
            "- **File Stem:** `{$stem}`",
            "- **Task:** {$revision->task_name}",
            '- **IMU Validation:** '.$revision->imu_status,
            '- **Narration:** '.($revision->narrated ? 'Yes' : 'No'),
            '- **Access Mode:** Read-Only Client Trial Sample (PII & personal consent records excluded)',
            '',
            '## Contents',
            "- `{$stem}.mp4` / `{$stem}_narrated.mp4` (or `r2_assets.json` with 10-minute signed download links)",
            "- `{$stem}_imu.csv`: 6-axis ACCEL + GYRO sensor telemetry on monotonic clock domain",
            "- `{$stem}_frame_timestamps.csv`: Per-frame presentation timestamps (`frame_index,pts_ns`)",
            "- `{$stem}_manifest.json`: Unified `sync`, `camera`, `imu`, `integrity` (SHA-256 + ECDSA signature), and `quality` telemetry",
            "- `{$stem}_metadata.json`, `{$stem}_inspection.json`, `{$stem}_review.json`",
            '',
        ]);
        if ($zip->addFromString('DATASET_DATASHEET.md', $datasheet)) {
            $added++;
        }

        $r2Assets = ClipAsset::query()
            ->where('clip_revision_id', $revision->id)
            ->where('storage_disk', 'r2')
            ->whereIn('asset_type', ['video', 'original_video', 'narration_video', 'imu_csv', 'frame_timestamps_csv', 'manifest_json'])
            ->get();

        if ($r2Assets->isNotEmpty()) {
            $r2Ready = $r2->isConfigured();
            $payload = [
                'clip_uuid' => $clip->uuid,
                'file_stem' => $stem,
                'note' => 'Large video & sensor assets are hosted on Cloudflare R2. Presigned URLs expire in 10 minutes.',
                'assets' => $r2Assets->map(fn (ClipAsset $asset): array => [
                    'asset_type' => $asset->asset_type,
                    'filename' => ClipFilename::forArtifact($stem, $asset->asset_type),
                    'size_bytes' => $asset->size_bytes,
                    'sha256' => $asset->sha256,
                    'download_url' => $r2Ready ? $r2->presignGetObject(
                        $asset->object_key,
                        600,
                        ClipFilename::forArtifact($stem, $asset->asset_type),
                    ) : null,
                ])->values()->all(),
            ];
            if ($zip->addFromString('r2_assets.json', json_encode($payload, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE))) {
                $added++;
            }
        }

        $zip->close();

        if ($added === 0) {
            @unlink($tempPath);
            abort(404, 'Tidak ada artefak yang tersedia.');
        }

        $downloadName = ClipFilename::forArtifact($stem, 'bundle');

        return response()->download($tempPath, $downloadName, [
            'Content-Type' => 'application/zip',
            'X-Content-Type-Options' => 'nosniff',
            'X-Robots-Tag' => 'noindex, nofollow, noarchive',
            'Cache-Control' => 'private, no-store',
        ])->deleteFileAfterSend(true);
    }

    private function approvedClipsQuery(): Builder
    {
        $latest = DB::table('qc_reviews')
            ->selectRaw('clip_revision_id, max(id) as latest_id')
            ->groupBy('clip_revision_id');

        return Clip::query()
            ->select([
                'clips.id',
                'clips.user_id',
                'clips.uuid',
                'clips.active_hash',
                'clips.received_at',
                'clip_revisions.task_name',
                'clip_revisions.imu_status',
                'clip_revisions.narrated',
            ])
            ->join('clip_revisions', function ($join): void {
                $join->on('clip_revisions.clip_id', '=', 'clips.id')
                    ->on('clip_revisions.hash', '=', 'clips.active_hash');
            })
            ->joinSub($latest, 'latest_reviews', 'latest_reviews.clip_revision_id', '=', 'clip_revisions.id')
            ->join('qc_reviews', 'qc_reviews.id', '=', 'latest_reviews.latest_id')
            ->where('clips.synthetic', false)
            ->where('qc_reviews.decision', 'approved');
    }

    private function findApprovedClipOrFail(string $uuid): Clip
    {
        return $this->approvedClipsQuery()
            ->where('clips.uuid', strtolower($uuid))
            ->firstOrFail();
    }

    /**
     * @param  array<string, mixed>  $data
     * @return array<string, mixed>
     */
    private function stripPii(array $data): array
    {
        $clean = [];
        foreach ($data as $key => $value) {
            if (is_string($key) && in_array(strtolower($key), self::PII_KEYS, true)) {
                continue;
            }
            $clean[$key] = is_array($value) ? $this->stripPii($value) : $value;
        }

        return $clean;
    }

    private function withSecurityHeaders(Response $response): Response
    {
        return $response
            ->header('X-Robots-Tag', 'noindex, nofollow, noarchive')
            ->header('X-Content-Type-Options', 'nosniff')
            ->header('X-Frame-Options', 'DENY')
            ->header('Referrer-Policy', 'no-referrer')
            ->header('Cache-Control', 'private, no-store');
    }
}
