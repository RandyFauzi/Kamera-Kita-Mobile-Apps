<?php

namespace App\Http\Controllers;

use App\Models\AdminUser;
use App\Models\Clip;
use App\Models\ClipAsset;
use App\Models\ClipRevision;
use App\Models\QcReview;
use App\Models\User;
use App\Services\AdminAudit;
use App\Services\ClipArchive;
use App\Services\ClipFilename;
use App\Services\ImuCsv;
use App\Services\ManifestVerifier;
use App\Services\R2StorageService;
use Carbon\CarbonImmutable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;
use Illuminate\View\View;
use JsonException;
use RuntimeException;
use Symfony\Component\HttpFoundation\BinaryFileResponse;
use Symfony\Component\HttpFoundation\StreamedResponse;
use Throwable;
use ZipArchive;

class AdminClipController extends Controller
{
    public function home(): View
    {
        Gate::authorize('viewAny', Clip::class);

        $baseQuery = $this->activeClips()->toBase();
        $counts = DB::query()->fromSub($baseQuery, 'queue')
            ->selectRaw('qc_status, count(*) as total')->groupBy('qc_status')->pluck('total', 'qc_status');
        $imuCounts = DB::query()->fromSub($baseQuery, 'queue')
            ->selectRaw('imu_status, count(*) as total')->groupBy('imu_status')->pluck('total', 'imu_status');
        $narratedCount = DB::query()->fromSub($baseQuery, 'queue')
            ->where('narrated', true)->count();

        $totalClips = (int) $counts->sum();
        $totalContributors = User::query()->count();
        $activeContributors = User::query()->where('active', true)->count();

        $today = CarbonImmutable::now('Asia/Makassar')->startOfDay();
        $windowStart = $today->subDays(6);
        $rawDates = Clip::query()
            ->where('received_at', '>=', $windowStart->utc())
            ->pluck('received_at')
            ->countBy(fn ($dt) => CarbonImmutable::parse($dt)->setTimezone('Asia/Makassar')->format('Y-m-d'));

        $dailyClips = [];
        for ($i = 0; $i < 7; $i++) {
            $day = $windowStart->addDays($i);
            $key = $day->format('Y-m-d');
            $dailyClips[] = [
                'label' => $day->format('d M'),
                'count' => (int) ($rawDates[$key] ?? 0),
            ];
        }

        $clips = $this->activeClips()->whereNull('qc_reviews.id')->latest('clips.received_at')->orderByDesc('clips.id')->limit(5)->get();

        $recentReviews = QcReview::query()
            ->join('clip_revisions', 'clip_revisions.id', '=', 'qc_reviews.clip_revision_id')
            ->select('qc_reviews.*', 'clip_revisions.clip_id', 'clip_revisions.hash', 'clip_revisions.task_name')
            ->latest('qc_reviews.id')->limit(5)->get();

        return view('admin.home', compact(
            'counts', 'imuCounts', 'narratedCount', 'totalClips',
            'totalContributors', 'activeContributors', 'dailyClips',
            'clips', 'recentReviews'
        ));
    }

    public function index(Request $request): View
    {
        Gate::authorize('viewAny', Clip::class);
        $filters = $this->validateFilters($request);
        $query = $this->filteredClips($filters);
        $clips = $query->paginate(20)->withQueryString();
        $contributors = User::query()->orderBy('name')->get(['id', 'name', 'email']);

        $baseQuery = $this->activeClips()->toBase();
        $qcCounts = DB::query()->fromSub($baseQuery, 'q')
            ->selectRaw('qc_status, count(*) as total')->groupBy('qc_status')->pluck('total', 'qc_status');
        $summaryCounts = [
            'all' => (int) $qcCounts->sum(),
            'pending' => (int) ($qcCounts['pending'] ?? 0),
            'approved' => (int) ($qcCounts['approved'] ?? 0),
            'revision_requested' => (int) ($qcCounts['revision_requested'] ?? 0),
            'imu_invalid' => (int) DB::query()->fromSub($baseQuery, 'q')->where('imu_status', 'invalid')->count(),
            'narrated' => (int) DB::query()->fromSub($baseQuery, 'q')->where('narrated', true)->count(),
        ];

        return view('admin.clips', compact('clips', 'filters', 'contributors', 'summaryCounts'));
    }

    public function bulkReview(Request $request, AdminAudit $audit): RedirectResponse
    {
        Gate::authorize('viewAny', Clip::class);
        $data = $request->validate([
            'clip_ids' => 'required|array|min:1|max:50',
            'clip_ids.*' => 'integer|distinct|exists:clips,id',
            'decision' => 'required|in:approved,revision_requested,rejected',
            'reason' => 'nullable|required_if:decision,revision_requested,rejected|string|max:2000',
        ], [
            'clip_ids.required' => 'Pilih minimal satu rekaman terlebih dahulu.',
            'decision.required' => 'Pilih keputusan QC massal.',
            'reason.required_if' => 'Isi alasan untuk keputusan Perlu revisi atau Ditolak.',
        ]);

        $selected = Clip::query()->whereIn('id', $data['clip_ids'])->get();
        foreach ($selected as $clip) {
            Gate::authorize('review', $clip);
        }

        $updated = 0;
        DB::transaction(function () use ($selected, $request, $data, $audit, &$updated): void {
            foreach ($selected as $clip) {
                $revision = $clip->revisions()->where('hash', $clip->active_hash)->first();
                if ($revision === null) {
                    continue;
                }
                $review = QcReview::create([
                    'clip_revision_id' => $revision->id,
                    'admin_user_id' => $request->user('admin')->id,
                    'decision' => $data['decision'],
                    'reason' => $data['reason'] ?? null,
                    'created_at' => now(),
                ]);
                $audit->record($request->user('admin'), 'qc.recorded', 'clip_revision', $revision->id, [
                    'decision' => $review->decision,
                    'qc_review_id' => $review->id,
                    'bulk' => true,
                ]);
                $updated++;
            }
        }, 3);

        return redirect()->route('admin.clips')->with('status', "$updated rekaman berhasil diperbarui keputusan QC-nya.");
    }

    public function export(Request $request, R2StorageService $r2): StreamedResponse
    {
        Gate::authorize('viewAny', Clip::class);
        $filters = $this->validateFilters($request);
        $format = $request->query('format') === 'json' ? 'json' : 'csv';
        $rows = $this->filteredClips($filters)->get();

        $revisionIds = $rows->pluck('revision_id')->filter()->unique()->values()->all();
        $assetsByRevision = $revisionIds === []
            ? collect()
            : ClipAsset::query()->whereIn('clip_revision_id', $revisionIds)->get()->groupBy('clip_revision_id');

        $r2Ready = $r2->isConfigured();
        $stamp = now('Asia/Makassar')->format('Ymd-His');

        if ($format === 'json') {
            $filename = "dataset-rekaman-{$stamp}.json";

            return response()->streamDownload(function () use ($rows, $assetsByRevision, $r2, $r2Ready): void {
                $items = [];
                foreach ($rows as $clip) {
                    $assets = $assetsByRevision->get($clip->revision_id, collect());
                    $video = $assets->firstWhere('asset_type', 'video');
                    $assetList = [];
                    foreach ($assets as $asset) {
                        $entry = [
                            'asset_type' => $asset->asset_type,
                            'storage_disk' => $asset->storage_disk,
                            'object_key' => $asset->object_key,
                            'size_bytes' => $asset->size_bytes,
                            'sha256' => $asset->sha256,
                        ];
                        if ($r2Ready && $asset->storage_disk === 'r2') {
                            $entry['presigned_url'] = $r2->presignGetObject($asset->object_key, 3600);
                        }
                        $assetList[] = $entry;
                    }
                    $items[] = [
                        'clip_uuid' => $clip->uuid,
                        'revision_hash' => $clip->active_hash,
                        'task_name' => $clip->task_name,
                        'contributor' => [
                            'id' => $clip->user_id,
                            'name' => $clip->owner->name ?? '',
                            'email' => $clip->owner->email ?? '',
                        ],
                        'narrated' => (bool) $clip->narrated,
                        'qc_status' => $clip->qc_status,
                        'imu_status' => $clip->imu_status,
                        'synthetic' => (bool) $clip->synthetic,
                        'duration_seconds' => $video?->duration_seconds,
                        'resolution' => $video?->resolution,
                        'fps' => $video?->fps,
                        'video_size_bytes' => $video?->size_bytes,
                        'received_at_wita' => $clip->received_at->setTimezone('Asia/Makassar')->format('Y-m-d H:i:s'),
                        'assets' => $assetList,
                    ];
                }
                echo json_encode([
                    'generated_at' => now('Asia/Makassar')->toIso8601String(),
                    'total' => count($items),
                    'clips' => $items,
                ], JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
            }, $filename, [
                'Content-Type' => 'application/json; charset=UTF-8',
                'Cache-Control' => 'private, no-store',
            ]);
        }

        $filename = "laporan-rekaman-{$stamp}.csv";

        return response()->streamDownload(function () use ($rows, $assetsByRevision): void {
            $out = fopen('php://output', 'wb');
            fputcsv($out, [
                'UUID Klip', 'Tugas', 'Kontributor', 'Email', 'Versi',
                'Status QC', 'Status IMU', 'Data Tes', 'Masuk (WITA)',
                'Durasi (dtk)', 'Resolusi', 'FPS', 'Ukuran Video (bytes)',
                'R2 Video Key', 'R2 IMU Key',
            ]);
            foreach ($rows as $clip) {
                $assets = $assetsByRevision->get($clip->revision_id, collect());
                $video = $assets->firstWhere('asset_type', 'video');
                $imu = $assets->firstWhere('asset_type', 'imu_csv');
                fputcsv($out, [
                    $clip->uuid,
                    $this->safeCsvCell($clip->task_name),
                    $this->safeCsvCell($clip->owner->name ?? ''),
                    $this->safeCsvCell($clip->owner->email ?? ''),
                    $clip->narrated ? 'Bernarasi' : 'Asli',
                    QcReview::LABELS[$clip->qc_status] ?? $clip->qc_status,
                    ImuCsv::LABELS[$clip->imu_status] ?? $clip->imu_status,
                    $clip->synthetic ? 'Ya' : 'Tidak',
                    $clip->received_at->setTimezone('Asia/Makassar')->format('Y-m-d H:i:s'),
                    $video?->duration_seconds ?? '',
                    $video?->resolution ?? '',
                    $video?->fps ?? '',
                    $video?->size_bytes ?? '',
                    $video?->object_key ?? '',
                    $imu?->object_key ?? '',
                ]);
            }
            fclose($out);
        }, $filename, [
            'Content-Type' => 'text/csv; charset=UTF-8',
            'Cache-Control' => 'private, no-store',
        ]);
    }

    public function show(Request $request, Clip $clip, ClipArchive $archive, ManifestVerifier $verifier): View
    {
        Gate::authorize('view', $clip);
        $requested = $request->validate(['revisi' => 'nullable|regex:/\A[a-f0-9]{64}\z/']);
        $revisions = $clip->revisions()->orderByDesc('id')->get();
        $revision = $revisions->firstWhere('hash', $requested['revisi'] ?? $clip->active_hash);
        abort_if($revision === null, 404);
        $history = QcReview::where('clip_revision_id', $revision->id)->with('reviewer')->latest('id')->paginate(10, pageName: 'riwayat')->withQueryString();
        $base = $archive->base($clip->user_id, $clip->uuid);
        $documents = [];
        foreach (['metadata', 'inspection', 'review'] as $name) {
            try {
                $documents[$name] = $archive->json($base, "revisions/{$revision->hash}/$name.json");
            } catch (JsonException|RuntimeException) {
                $documents[$name] = null;
            }
        }
        $consents = $archive->consentNames($base, $revision->hash);
        $hasImu = $archive->file($base, 'source/imu.csv') !== null
            || ClipAsset::query()->where('clip_revision_id', $revision->id)->where('asset_type', 'imu_csv')->exists();
        $hasFrameTimestamps = $archive->file($base, 'source/frame_timestamps.csv') !== null
            || ClipAsset::query()->where('clip_revision_id', $revision->id)->where('asset_type', 'frame_timestamps_csv')->exists();
        $hasManifest = $archive->file($base, 'source/manifest.json') !== null
            || ClipAsset::query()->where('clip_revision_id', $revision->id)->where('asset_type', 'manifest_json')->exists();
        $manifest = null;
        try {
            $manifest = $archive->json($base, 'source/manifest.json');
        } catch (JsonException|RuntimeException) {
            $manifest = null;
        }
        $hasOriginal = $archive->file($base, 'source/video.mp4') !== null
            || ClipAsset::query()->where('clip_revision_id', $revision->id)->where('asset_type', 'video')->exists();
        $videoAsset = ClipAsset::query()
            ->where('clip_revision_id', $revision->id)
            ->where('asset_type', 'video')
            ->latest('id')
            ->first();
        $hasSelectedVideo = $hasOriginal;
        if ($revision->narrated) {
            $hasR2Narration = ClipAsset::query()->where('clip_revision_id', $revision->id)->where('asset_type', 'narration_video')->exists();
            if ($hasR2Narration) {
                $hasSelectedVideo = true;
            } else {
                try {
                    $narration = $archive->narration($base, $revision->hash);
                    $hasSelectedVideo = $narration !== null && $archive->file($base, $narration) !== null;
                } catch (JsonException|RuntimeException) {
                    $hasSelectedVideo = false;
                }
            }
        }
        $latest = $history->currentPage() === 1 ? $history->first() : $revision->latestReview()->first();
        $qcBlockers = $this->qcApprovalBlockers($documents);
        $fileStem = ClipFilename::stem($clip, $revision, is_array($documents['metadata'] ?? null) ? $documents['metadata'] : null);
        $manifestVerification = $verifier->verify($manifest, $videoAsset?->sha256, (int) $clip->user_id);

        return view('admin.clip', compact(
            'clip', 'revision', 'revisions', 'documents', 'consents', 'hasImu',
            'hasFrameTimestamps', 'hasManifest', 'manifest', 'hasOriginal',
            'videoAsset', 'hasSelectedVideo', 'history', 'latest', 'qcBlockers',
            'fileStem', 'manifestVerification'
        ));
    }

    public function certificate(Request $request, Clip $clip, string $hash, ClipArchive $archive, ManifestVerifier $verifier): View|\Illuminate\Http\Response
    {
        Gate::authorize('view', $clip);
        $revision = $clip->revisions()->where('hash', $hash)->firstOrFail();
        $base = $archive->base($clip->user_id, $clip->uuid);
        $documents = [];
        foreach (['metadata', 'review'] as $name) {
            try {
                $documents[$name] = $archive->json($base, "revisions/{$revision->hash}/$name.json");
            } catch (JsonException|RuntimeException) {
                $documents[$name] = null;
            }
        }
        $manifest = null;
        try {
            $manifest = $archive->json($base, 'source/manifest.json');
        } catch (JsonException|RuntimeException) {
            $manifest = null;
        }
        $consents = $archive->consentNames($base, $revision->hash);
        $videoAsset = ClipAsset::query()
            ->where('clip_revision_id', $revision->id)
            ->where('asset_type', 'video')
            ->latest('id')
            ->first();
        $latestQc = $revision->latestReview()->first();
        $certificate = $verifier->buildCertificate(
            $clip,
            $revision,
            $manifest,
            is_array($documents['metadata'] ?? null) ? $documents['metadata'] : null,
            is_array($documents['review'] ?? null) ? $documents['review'] : null,
            $videoAsset,
            $latestQc,
            $consents,
        );

        if ($request->query('format') === 'json') {
            $stem = ClipFilename::stem($clip, $revision, is_array($documents['metadata'] ?? null) ? $documents['metadata'] : null);

            return response(
                json_encode($certificate, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE),
                200,
                [
                    'Content-Type' => 'application/json; charset=UTF-8',
                    'Content-Disposition' => "attachment; filename=\"{$stem}_certificate.json\"",
                    'Cache-Control' => 'private, no-store',
                ],
            );
        }

        return view('admin.certificate', compact('clip', 'revision', 'certificate'));
    }

    /**
     * Technical QC guard: prevents approving clips that exceed the 20-minute cap
     * (with a 2-second MP4 encoder/audio rounding tolerance) or fail automated
     * technical checks in inspection.json.
     *
     * @param  array<string, mixed>  $documents
     * @return list<string>
     */
    private function qcApprovalBlockers(array $documents): array
    {
        $maxDurationSec = 1200.0;
        $toleranceSec = 2.0;

        $blockers = [];
        $meta = is_array($documents['metadata'] ?? null) ? $documents['metadata'] : [];
        $insp = is_array($documents['inspection'] ?? null) ? $documents['inspection'] : [];

        $durationSec = null;
        if (isset($insp['duration_ms']) && is_numeric($insp['duration_ms'])) {
            $durationSec = ((float) $insp['duration_ms']) / 1000.0;
        } elseif (isset($meta['duration']) && is_numeric($meta['duration'])) {
            $durationSec = (float) $meta['duration'];
        }
        $exceedsMaxDuration = $durationSec !== null && $durationSec > ($maxDurationSec + $toleranceSec);
        if ($exceedsMaxDuration) {
            $blockers[] = sprintf(
                'Durasi video melebihi batas maksimal 20 menit (%.1f detik). Tidak dapat disetujui.',
                $durationSec,
            );
        }

        $withinDurationTolerance = $durationSec !== null
            && $durationSec >= 60.0
            && $durationSec <= ($maxDurationSec + $toleranceSec);

        $checks = is_array($insp['checks'] ?? null) ? $insp['checks'] : [];
        foreach ($checks as $label => $passed) {
            if ($passed !== false) {
                continue;
            }
            $labelLower = mb_strtolower((string) $label);
            $isDurationRangeCheck = str_contains($labelLower, 'durasi') && str_contains($labelLower, '20');
            if ($isDurationRangeCheck && $withinDurationTolerance) {
                continue;
            }
            $blockers[] = "Gagal pemeriksaan teknis: {$label}.";
        }

        return $blockers;
    }

    public function artifact(Request $request, Clip $clip, string $hash, string $artifact, ClipArchive $archive, R2StorageService $r2): \Symfony\Component\HttpFoundation\Response
    {
        Gate::authorize('download', $clip);
        $revision = $clip->revisions()->where('hash', $hash)->firstOrFail();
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

        $assetType = match ($artifact) {
            'original' => 'video',
            'narration' => 'narration_video',
            'imu' => 'imu_csv',
            'frame_timestamps' => 'frame_timestamps_csv',
            'manifest' => 'manifest_json',
            default => null,
        };
        if ($assetType !== null) {
            $r2Asset = ClipAsset::query()
                ->where('clip_revision_id', $revision->id)
                ->where('asset_type', $assetType)
                ->where('storage_disk', 'r2')
                ->first();
            if ($r2Asset !== null && $r2->isConfigured()) {
                return redirect()->away(
                    $r2->presignGetObject(
                        $r2Asset->object_key,
                        900,
                        $forceDownload ? $downloadFilename : null,
                    )
                );
            }
        }

        try {
            $relative = match ($artifact) {
                'original' => 'source/video.mp4',
                'narration' => $archive->narration($base, $hash),
                'imu' => 'source/imu.csv',
                'frame_timestamps' => 'source/frame_timestamps.csv',
                'manifest' => 'source/manifest.json',
                'metadata', 'inspection', 'review' => "revisions/$hash/$artifact.json",
                default => in_array($artifact, $archive->consentNames($base, $hash), true)
                    ? "revisions/$hash/consent/$artifact" : null,
            };
        } catch (JsonException|RuntimeException) {
            abort(404);
        }

        $file = $relative === null ? null : $archive->file($base, $relative);
        abort_if($file === null, 404);
        $headers = ['Cache-Control' => 'private, no-store', 'X-Content-Type-Options' => 'nosniff'];
        if (in_array($artifact, ['original', 'narration'], true) && ! $forceDownload) {
            return response()->file($file, $headers + ['Content-Type' => 'video/mp4']);
        }

        $finalName = $forceDownload
            && in_array($artifact, ['original', 'narration', 'imu', 'frame_timestamps', 'manifest', 'metadata', 'inspection', 'review'], true)
            ? $downloadFilename
            : basename($relative);

        return response()->download($file, $finalName, $headers + ['Content-Type' => 'application/octet-stream']);
    }

    public function bundle(Clip $clip, string $hash, ClipArchive $archive, R2StorageService $r2, ManifestVerifier $verifier): BinaryFileResponse
    {
        Gate::authorize('download', $clip);
        $revision = $clip->revisions()->where('hash', $hash)->firstOrFail();
        $base = $archive->base($clip->user_id, $clip->uuid);
        $meta = null;
        try {
            $meta = $archive->json($base, "revisions/{$revision->hash}/metadata.json");
        } catch (JsonException|RuntimeException) {
            $meta = null;
        }
        $stem = ClipFilename::stem($clip, $revision, is_array($meta) ? $meta : null);

        abort_unless(class_exists(ZipArchive::class), 500, 'Ekstensi ZIP tidak tersedia di server.');

        $tempPath = tempnam(sys_get_temp_dir(), 'kk_zip_');
        if ($tempPath === false) {
            throw new RuntimeException('Gagal membuat berkas ZIP sementara.');
        }

        $zip = new ZipArchive;
        if ($zip->open($tempPath, ZipArchive::CREATE | ZipArchive::OVERWRITE) !== true) {
            @unlink($tempPath);
            throw new RuntimeException('Gagal membuka arsip ZIP.');
        }

        $candidates = [
            'source/video.mp4' => ClipFilename::forArtifact($stem, 'original'),
            'source/imu.csv' => 'imu.csv',
            'source/frame_timestamps.csv' => 'frame_timestamps.csv',
            'source/manifest.json' => 'manifest.json',
            "revisions/$hash/metadata.json" => 'metadata.json',
            "revisions/$hash/inspection.json" => 'inspection.json',
            "revisions/$hash/review.json" => 'review.json',
        ];
        if ($revision->narrated) {
            try {
                $narration = $archive->narration($base, $hash);
                if ($narration !== null) {
                    $candidates[$narration] = ClipFilename::forArtifact($stem, 'narration');
                }
            } catch (JsonException|RuntimeException) {
                // Skip invalid narration reference when bundling available artifacts.
            }
        }
        foreach ($archive->consentNames($base, $hash) as $consentName) {
            $candidates["revisions/$hash/consent/$consentName"] = "consent/$consentName";
        }

        $added = 0;
        foreach ($candidates as $relative => $entryName) {
            $file = $archive->file($base, $relative);
            if ($file !== null && $zip->addFile($file, $entryName)) {
                $added++;
            }
        }

        $datasheet = implode("\n", [
            '# KameraKita AI — Egocentric Skilled-Trade Dataset Datasheet',
            '',
            "- **Clip UUID:** `{$clip->uuid}`",
            "- **Revision Hash:** `{$hash}`",
            "- **Task:** {$revision->task_name}",
            "- **Schema Version:** `3.3`",
            '- **Files Included (Unencrypted):**',
            '  - `video.mp4` (or via `r2_assets.json` presigned URL): 1080p 30 FPS H.264 + AAC egocentric video.',
            '  - `imu.csv`: Strictly monotonic 100 Hz accelerometer (m/s^2) and gyroscope (rad/s) streams.',
            '  - `frame_timestamps.csv`: Per-frame presentation timestamps (`frame_index,pts_ns`) on the same monotonic clock domain as `imu.csv`.',
            '  - `manifest.json`: Unified `sync`, `camera` (mount, lens, intrinsics fx/fy/cx/cy/hfov_deg), `imu` (rate/jitter), and `quality` (hand_in_frame_ratio, blur_score, face_pii_detected) telemetry.',
            '  - `metadata.json`, `inspection.json`, `review.json`, and `consent/*` (when applicable).',
            '- **Verification:** Run `python tools/verify_sample.py <clip_folder>` before delivery.',
            '- **Privacy Notice:** Check `quality.face_pii_detected` in `manifest.json`; if `true`, apply face blurring before external annotator or buyer delivery.',
            '',
        ]);
        if ($zip->addFromString('DATASET_DATASHEET.md', $datasheet)) {
            $added++;
        }

        $manifestForCert = null;
        try {
            $manifestForCert = $archive->json($base, 'source/manifest.json');
        } catch (JsonException|RuntimeException) {
            $manifestForCert = null;
        }
        $reviewForCert = null;
        try {
            $reviewForCert = $archive->json($base, "revisions/$hash/review.json");
        } catch (JsonException|RuntimeException) {
            $reviewForCert = null;
        }
        $videoAssetForCert = ClipAsset::query()
            ->where('clip_revision_id', $revision->id)
            ->where('asset_type', 'video')
            ->latest('id')
            ->first();
        $certPayload = $verifier->buildCertificate(
            $clip,
            $revision,
            $manifestForCert,
            is_array($meta) ? $meta : null,
            is_array($reviewForCert) ? $reviewForCert : null,
            $videoAssetForCert,
            $revision->latestReview()->first(),
            $archive->consentNames($base, $hash),
        );
        if ($zip->addFromString('certificate.json', json_encode($certPayload, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE))) {
            $added++;
        }

        $r2Assets = ClipAsset::query()
            ->where('clip_revision_id', $revision->id)
            ->where('storage_disk', 'r2')
            ->get();
        if ($r2Assets->isNotEmpty()) {
            $r2Ready = $r2->isConfigured();
            $manifestPayload = [
                'clip_uuid' => $clip->uuid,
                'revision_hash' => $hash,
                'note' => 'Aset video & sensor disimpan di Cloudflare R2 agar tidak membebani server web.',
                'assets' => $r2Assets->map(fn (ClipAsset $asset): array => [
                    'asset_type' => $asset->asset_type,
                    'object_key' => $asset->object_key,
                    'size_bytes' => $asset->size_bytes,
                    'sha256' => $asset->sha256,
                    'download_url' => $r2Ready ? $r2->presignGetObject(
                        $asset->object_key,
                        3600,
                        ClipFilename::forArtifact($stem, $asset->asset_type),
                    ) : null,
                ])->values()->all(),
            ];
            if ($zip->addFromString('r2_assets.json', json_encode($manifestPayload, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE))) {
                $added++;
            }
        }

        $zip->close();

        if ($added === 0) {
            @unlink($tempPath);
            abort(404, 'Tidak ada artefak yang tersedia untuk dikemas.');
        }

        $downloadName = ClipFilename::forArtifact($stem, 'bundle');

        return response()->download($tempPath, $downloadName, [
            'Content-Type' => 'application/zip',
            'Cache-Control' => 'private, no-store',
        ])->deleteFileAfterSend(true);
    }

    public function review(Request $request, Clip $clip, string $hash, AdminAudit $audit, ClipArchive $archive): RedirectResponse
    {
        Gate::authorize('review', $clip);
        $revision = $clip->revisions()->where('hash', $hash)->firstOrFail();
        $data = $request->validate([
            'decision' => 'required|in:approved,revision_requested,rejected',
            'reason' => 'nullable|required_if:decision,revision_requested,rejected|string|max:2000',
        ], [
            'decision.required' => 'Pilih keputusan QC.',
            'reason.required_if' => 'Isi alasan agar keputusan dapat ditindaklanjuti.',
            'reason.max' => 'Alasan maksimal 2.000 karakter.',
        ]);

        if ($data['decision'] === 'approved') {
            $base = $archive->base($clip->user_id, $clip->uuid);
            $docs = [];
            foreach (['metadata', 'inspection'] as $name) {
                try {
                    $docs[$name] = $archive->json($base, "revisions/{$revision->hash}/$name.json");
                } catch (JsonException|RuntimeException) {
                    $docs[$name] = null;
                }
            }
            $blockers = $this->qcApprovalBlockers($docs);
            if ($blockers !== []) {
                return back()
                    ->withInput()
                    ->withErrors(['decision' => implode(' ', $blockers)]);
            }
        }

        DB::transaction(function () use ($revision, $request, $data, $audit): void {
            $review = QcReview::create($data + [
                'clip_revision_id' => $revision->id,
                'admin_user_id' => $request->user('admin')->id,
                'created_at' => now(),
            ]);
            $audit->record($request->user('admin'), 'qc.recorded', 'clip_revision', $revision->id, [
                'decision' => $review->decision,
                'qc_review_id' => $review->id,
            ]);
        }, 3);

        return redirect()->route('admin.clips.show', ['clip' => $clip, 'revisi' => $hash])->with('status', 'Keputusan QC tersimpan.');
    }

    public function destroy(Request $request, Clip $clip, AdminAudit $audit, R2StorageService $r2): RedirectResponse
    {
        Gate::authorize('delete', $clip);

        $result = $this->deleteClipWithStorage($clip, $request->user('admin'), $audit, $r2);

        $message = 'Rekaman berhasil dihapus dari database dan penyimpanan lokal';
        if ($result['r2_deleted'] > 0) {
            $message .= " ({$result['r2_deleted']} objek R2 dihapus)";
        }
        $message .= '.';
        if ($result['r2_failed'] > 0) {
            $message .= " Peringatan: {$result['r2_failed']} objek R2 gagal dihapus dan tercatat di log.";
        }

        return redirect()->route('admin.clips')->with('status', $message);
    }

    public function bulkDestroy(Request $request, AdminAudit $audit, R2StorageService $r2): RedirectResponse
    {
        Gate::authorize('deleteAny', Clip::class);

        $data = $request->validate([
            'clip_ids' => 'required|array|min:1|max:50',
            'clip_ids.*' => 'integer|min:1',
        ], [
            'clip_ids.required' => 'Pilih minimal satu rekaman untuk dihapus.',
            'clip_ids.min' => 'Pilih minimal satu rekaman untuk dihapus.',
            'clip_ids.max' => 'Maksimal 50 rekaman dapat dihapus sekaligus.',
        ]);

        $clips = Clip::query()->whereIn('id', $data['clip_ids'])->get();
        if ($clips->isEmpty()) {
            return redirect()->route('admin.clips')->withErrors(['clip_ids' => 'Rekaman terpilih tidak ditemukan.']);
        }

        $deletedCount = 0;
        $r2Deleted = 0;
        $r2Failed = 0;

        foreach ($clips as $clip) {
            $res = $this->deleteClipWithStorage($clip, $request->user('admin'), $audit, $r2);
            $deletedCount++;
            $r2Deleted += $res['r2_deleted'];
            $r2Failed += $res['r2_failed'];
        }

        $message = "{$deletedCount} rekaman berhasil dihapus";
        if ($r2Deleted > 0) {
            $message .= " ({$r2Deleted} objek R2 dibersihkan)";
        }
        $message .= '.';
        if ($r2Failed > 0) {
            $message .= " Peringatan: {$r2Failed} objek R2 gagal dihapus dan tercatat di log.";
        }

        return redirect()->route('admin.clips')->with('status', $message);
    }

    /**
     * @return array{r2_deleted:int, r2_failed:int, local_deleted:bool}
     */
    private function deleteClipWithStorage(Clip $clip, AdminUser $admin, AdminAudit $audit, R2StorageService $r2): array
    {
        $clipId = $clip->id;
        $ownerId = $clip->user_id;
        $clipUuid = $clip->uuid;
        $revisionIds = $clip->revisions()->pluck('id')->all();

        $r2Keys = $revisionIds !== []
            ? ClipAsset::query()
                ->whereIn('clip_revision_id', $revisionIds)
                ->where('storage_disk', 'r2')
                ->pluck('object_key')
                ->filter(fn ($key): bool => is_string($key) && $key !== '')
                ->unique()
                ->values()
                ->all()
            : [];

        DB::transaction(function () use ($clip, $clipId, $ownerId, $clipUuid, $revisionIds, $r2Keys, $admin, $audit): void {
            if ($revisionIds !== []) {
                QcReview::query()->whereIn('clip_revision_id', $revisionIds)->delete();
                ClipAsset::query()->whereIn('clip_revision_id', $revisionIds)->delete();
                ClipRevision::query()->whereIn('id', $revisionIds)->delete();
            }

            $clip->delete();

            $audit->record($admin, 'clip.deleted', 'clip', $clipId, [
                'uuid' => $clipUuid,
                'owner_id' => $ownerId,
                'revisions_count' => count($revisionIds),
                'r2_objects_count' => count($r2Keys),
            ]);
        }, 3);

        $r2Deleted = 0;
        $r2Failed = 0;

        if ($r2Keys !== [] && $r2->isConfigured()) {
            foreach ($r2Keys as $key) {
                try {
                    if ($r2->deleteObject($key)) {
                        $r2Deleted++;
                    } else {
                        $r2Failed++;
                        Log::warning('Failed to delete R2 object for deleted clip', [
                            'clip_id' => $clipId,
                            'object_key' => $key,
                        ]);
                    }
                } catch (Throwable $e) {
                    $r2Failed++;
                    Log::warning('Exception while deleting R2 object for deleted clip', [
                        'clip_id' => $clipId,
                        'object_key' => $key,
                        'error' => $e->getMessage(),
                    ]);
                }
            }
        }

        $localDeleted = false;
        if (preg_match('/^[a-f0-9-]{8,64}$/i', (string) $clipUuid) === 1) {
            $localDir = Storage::disk('local')->path("clips/{$ownerId}/{$clipUuid}");
            if (File::isDirectory($localDir)) {
                $localDeleted = File::deleteDirectory($localDir);
            }
        }

        return [
            'r2_deleted' => $r2Deleted,
            'r2_failed' => $r2Failed,
            'local_deleted' => $localDeleted,
        ];
    }

    private function validateFilters(Request $request): array
    {
        return $request->validate([
            'q' => 'nullable|string|max:120',
            'status' => ['nullable', Rule::in(array_keys(QcReview::LABELS))],
            'imu' => ['nullable', Rule::in(array_keys(ImuCsv::LABELS))],
            'narrated' => 'nullable|in:0,1',
            'synthetic' => 'nullable|in:0,1',
            'contributor' => 'nullable|integer|min:1',
            'date' => 'nullable|date_format:Y-m-d',
            'date_from' => 'nullable|date_format:Y-m-d',
            'date_to' => 'nullable|date_format:Y-m-d',
            'sort' => 'nullable|in:latest,oldest,task',
        ]);
    }

    private function filteredClips(array $filters): Builder
    {
        $query = $this->activeClips();

        if (! empty($filters['q'])) {
            $term = '%'.strtr(mb_strtolower($filters['q']), ['!' => '!!', '%' => '!%', '_' => '!_']).'%';
            $query->where(function (Builder $search) use ($term): void {
                $search->whereRaw("lower(clip_revisions.task_name) like ? escape '!'", [$term])
                    ->orWhereRaw("lower(clips.uuid) like ? escape '!'", [$term])
                    ->orWhereHas('owner', fn (Builder $owner) => $owner
                        ->whereRaw("lower(name) like ? escape '!'", [$term])
                        ->orWhereRaw("lower(email) like ? escape '!'", [$term]));
            });
        }
        if (! empty($filters['status'])) {
            $filters['status'] === 'pending'
                ? $query->whereNull('qc_reviews.id')
                : $query->where('qc_reviews.decision', $filters['status']);
        }
        if (! empty($filters['imu'])) {
            $query->where('clip_revisions.imu_status', $filters['imu']);
        }
        if (isset($filters['narrated'])) {
            $query->where('clip_revisions.narrated', (bool) $filters['narrated']);
        }
        if (isset($filters['synthetic'])) {
            $query->where('clips.synthetic', (bool) $filters['synthetic']);
        }
        if (! empty($filters['contributor'])) {
            $query->where('clips.user_id', (int) $filters['contributor']);
        }
        if (! empty($filters['date'])) {
            $day = CarbonImmutable::parse($filters['date'], 'Asia/Makassar')->startOfDay();
            $query->where('clips.received_at', '>=', $day->utc())->where('clips.received_at', '<', $day->addDay()->utc());
        } else {
            if (! empty($filters['date_from'])) {
                $from = CarbonImmutable::parse($filters['date_from'], 'Asia/Makassar')->startOfDay();
                $query->where('clips.received_at', '>=', $from->utc());
            }
            if (! empty($filters['date_to'])) {
                $to = CarbonImmutable::parse($filters['date_to'], 'Asia/Makassar')->startOfDay()->addDay();
                $query->where('clips.received_at', '<', $to->utc());
            }
        }

        return match ($filters['sort'] ?? 'latest') {
            'oldest' => $query->oldest('clips.received_at')->orderBy('clips.id'),
            'task' => $query->orderBy('clip_revisions.task_name')->latest('clips.received_at'),
            default => $query->latest('clips.received_at')->orderByDesc('clips.id'),
        };
    }

    private function safeCsvCell(string $value): string
    {
        return preg_match('/\A[=+\-@]/', $value) ? "'".$value : $value;
    }

    private function activeClips(): Builder
    {
        $latestReviews = QcReview::query()->selectRaw('clip_revision_id, max(id) as latest_id')->groupBy('clip_revision_id');

        return Clip::query()->with('owner')
            ->join('clip_revisions', function ($join): void {
                $join->on('clip_revisions.clip_id', '=', 'clips.id')->on('clip_revisions.hash', '=', 'clips.active_hash');
            })
            ->leftJoinSub($latestReviews, 'latest_reviews', 'latest_reviews.clip_revision_id', '=', 'clip_revisions.id')
            ->leftJoin('qc_reviews', 'qc_reviews.id', '=', 'latest_reviews.latest_id')
            ->select('clips.*', 'clip_revisions.id as revision_id', 'clip_revisions.task_name', 'clip_revisions.imu_status', 'clip_revisions.narrated')
            ->selectRaw("coalesce(qc_reviews.decision, 'pending') as qc_status");
    }
}
