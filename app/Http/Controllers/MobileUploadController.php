<?php

namespace App\Http\Controllers;

use App\Models\Clip;
use App\Models\ClipAsset;
use App\Models\ClipRevision;
use App\Models\UploadSession;
use App\Services\ClipIndexer;
use App\Services\ImuCsv;
use App\Services\R2StorageService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use RuntimeException;
use Throwable;

class MobileUploadController extends Controller
{
    private const DEFAULT_CHUNK_SIZE = 5242880; // 5 MB

    public function init(Request $request, R2StorageService $r2)
    {
        $data = $request->validate([
            'clip_id' => 'required|uuid',
            'asset_type' => 'required|in:video,narration_video',
            'total_bytes' => 'required|integer|min:1',
            'chunk_size' => 'nullable|integer|min:1048576|max:16777216',
            'sha256' => ['nullable', 'string', 'regex:/\A[a-fA-F0-9]{64}\z/'],
        ]);
        $expectedSha = isset($data['sha256']) ? strtolower($data['sha256']) : null;

        $ownerId = $request->user()->getKey();
        $clipUuid = strtolower($data['clip_id']);
        $chunkSize = (int) ($data['chunk_size'] ?? self::DEFAULT_CHUNK_SIZE);
        $totalBytes = (int) $data['total_bytes'];
        $totalParts = (int) ceil($totalBytes / $chunkSize);
        abort_unless($totalParts >= 1 && $totalParts <= 10000, 422, 'Total parts out of range.');

        $ext = 'mp4';
        $prefix = $data['asset_type'] === 'video' ? 'video' : 'narration_'.Str::uuid();
        $objectKey = "clips/{$ownerId}/{$clipUuid}/{$prefix}.{$ext}";

        if ($r2->isConfigured()) {
            $providerUploadId = $r2->createMultipartUpload($objectKey, 'video/mp4');
            $session = UploadSession::query()->create([
                'user_id' => $ownerId,
                'clip_uuid' => $clipUuid,
                'asset_type' => $data['asset_type'],
                'storage_disk' => 'r2',
                'object_key' => $objectKey,
                'provider_upload_id' => $providerUploadId,
                'total_bytes' => $totalBytes,
                'chunk_size' => $chunkSize,
                'uploaded_parts' => [],
                'expected_sha256' => $expectedSha,
                'status' => 'uploading',
                'expires_at' => now()->addHours(24),
            ]);

            $presignedParts = [];
            for ($part = 1; $part <= $totalParts; $part++) {
                $presignedParts[] = [
                    'part_number' => $part,
                    'url' => $r2->presignUploadPart($objectKey, $providerUploadId, $part, 7200),
                ];
            }

            return response()->json([
                'upload_session_id' => $session->id,
                'driver' => 'r2_multipart',
                'chunk_size' => $chunkSize,
                'total_parts' => $totalParts,
                'parts' => $presignedParts,
            ]);
        }

        $session = UploadSession::query()->create([
            'user_id' => $ownerId,
            'clip_uuid' => $clipUuid,
            'asset_type' => $data['asset_type'],
            'storage_disk' => 'local',
            'object_key' => $objectKey,
            'provider_upload_id' => null,
            'total_bytes' => $totalBytes,
            'chunk_size' => $chunkSize,
            'uploaded_parts' => [],
            'expected_sha256' => $expectedSha,
            'status' => 'uploading',
            'expires_at' => now()->addHours(24),
        ]);

        return response()->json([
            'upload_session_id' => $session->id,
            'driver' => 'server_chunks',
            'chunk_size' => $chunkSize,
            'total_parts' => $totalParts,
        ]);
    }

    public function uploadPart(Request $request, UploadSession $session)
    {
        abort_unless($session->user_id === $request->user()->getKey(), 403);
        abort_unless($session->storage_disk === 'local' && $session->status === 'uploading', 422);

        $data = $request->validate([
            'part_number' => 'required|integer|min:1|max:10000',
            'chunk' => 'required|file|max:20480',
        ]);

        $partNumber = (int) $data['part_number'];
        $dir = Storage::disk('local')->path("chunks/{$session->user_id}/{$session->id}");
        File::ensureDirectoryExists($dir);

        $target = "$dir/part_{$partNumber}.part";
        if (! copy($request->file('chunk')->getRealPath(), $target)) {
            throw new RuntimeException('Cannot store part');
        }

        return response()->json(['part_number' => $partNumber]);
    }

    public function complete(
        Request $request,
        UploadSession $session,
        R2StorageService $r2,
        ImuCsv $imu,
        ClipIndexer $indexer,
    ) {
        abort_unless($session->user_id === $request->user()->getKey(), 403);
        abort_unless($session->status === 'uploading', 422, 'Upload session is not active.');

        $data = $request->validate([
            'clip_id' => 'required|uuid',
            'metadata' => 'required|json|max:16384',
            'inspection' => 'required|json|max:32768',
            'review' => 'required|json|max:16384',
            'parts' => 'nullable|json|max:65536',
            'video_sha256' => ['nullable', 'string', 'regex:/\A[a-fA-F0-9]{64}\z/'],
            'narration_session_id' => 'nullable|uuid',
            'narration_sha256' => ['nullable', 'string', 'regex:/\A[a-fA-F0-9]{64}\z/'],
            'narration_parts' => 'nullable|json|max:65536',
            'sensor' => 'required|file|mimetypes:text/plain,text/csv,application/csv|max:524288',
            'frame_timestamps' => 'nullable|file|mimetypes:text/plain,text/csv,application/csv|max:102400',
            'manifest' => 'nullable|file|max:512',
            'consent' => 'sometimes|array|max:32',
            'consent.*' => 'file|mimes:pdf,jpg,jpeg,png|max:20480',
        ]);

        $metadata = json_decode($data['metadata'], true, 32, JSON_THROW_ON_ERROR);
        validator((array) $metadata, [
            'task_name' => 'required|string|max:120',
            'category' => 'required|string|max:120',
            'workplace_type' => 'required|string|max:120',
            'country' => 'required|string|max:120',
            'recorder_role' => 'required|string|max:120',
            'device' => 'required|string|max:180',
            'resolution' => 'required|string',
            'fps' => 'nullable|numeric',
            'duration' => 'required|numeric',
            'narrated' => 'required|boolean',
        ])->validate();

        $ownerId = $request->user()->getKey();
        $clipUuid = strtolower($data['clip_id']);

        [$imuStatus, $imuError] = $imu->inspect($request->file('sensor')->getRealPath());
        if ($imuStatus === 'unchecked') {
            throw new RuntimeException($imuError);
        }
        abort_unless($imuStatus === 'valid', 422, $imuError);

        if ($session->storage_disk === 'r2') {
            $parts = json_decode((string) ($data['parts'] ?? '[]'), true, 32, JSON_THROW_ON_ERROR);
            abort_unless(is_array($parts) && count($parts) > 0, 422, 'Missing R2 uploaded parts.');
            $r2->completeMultipartUpload($session->object_key, (string) $session->provider_upload_id, $parts);

            $narrationSession = null;
            if (! empty($data['narration_session_id'])) {
                $narrationSession = UploadSession::query()
                    ->where('id', $data['narration_session_id'])
                    ->where('user_id', $ownerId)
                    ->firstOrFail();
                $nParts = json_decode((string) ($data['narration_parts'] ?? '[]'), true, 32, JSON_THROW_ON_ERROR);
                $r2->completeMultipartUpload($narrationSession->object_key, (string) $narrationSession->provider_upload_id, $nParts);
                $narrationSession->update(['status' => 'completed', 'uploaded_parts' => $nParts]);
            }

            $imuKey = "clips/{$ownerId}/{$clipUuid}/imu.csv";
            $imuContents = File::get($request->file('sensor')->getRealPath());
            $r2->putObject($imuKey, $imuContents, 'text/csv');

            $frameTsKey = null;
            $frameTsContents = null;
            if ($request->file('frame_timestamps') !== null) {
                $frameTsKey = "clips/{$ownerId}/{$clipUuid}/frame_timestamps.csv";
                $frameTsContents = File::get($request->file('frame_timestamps')->getRealPath());
                $r2->putObject($frameTsKey, $frameTsContents, 'text/csv');
            }

            $manifestKey = null;
            $manifestSha = null;
            $manifestContents = null;
            if ($request->file('manifest') !== null) {
                $manifestKey = "clips/{$ownerId}/{$clipUuid}/manifest.json";
                $manifestContents = File::get($request->file('manifest')->getRealPath());
                $manifestSha = hash('sha256', $manifestContents);
                $r2->putObject($manifestKey, $manifestContents, 'application/json');
            }

            $base = Storage::disk('local')->path("clips/{$ownerId}/$clipUuid");
            File::ensureDirectoryExists("$base/source");
            if ($manifestContents !== null) {
                File::put("$base/source/manifest.json", $manifestContents);
            }
            if ($frameTsContents !== null) {
                File::put("$base/source/frame_timestamps.csv", $frameTsContents);
            }
            $partsHash = [];
            $metaJson = json_encode($metadata, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE | JSON_THROW_ON_ERROR);
            $inspJson = json_encode(json_decode($data['inspection'], true, 32, JSON_THROW_ON_ERROR), JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE | JSON_THROW_ON_ERROR);
            $revJson = json_encode(json_decode($data['review'], true, 32, JSON_THROW_ON_ERROR), JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE | JSON_THROW_ON_ERROR);
            $partsHash[] = hash('sha256', $metaJson);
            $partsHash[] = hash('sha256', $inspJson);
            $partsHash[] = hash('sha256', $revJson);
            $version = hash('sha256', implode(':', $partsHash));

            $revisionDir = "$base/revisions/$version";
            File::ensureDirectoryExists($revisionDir);
            File::put("$revisionDir/metadata.json", $metaJson);
            File::put("$revisionDir/inspection.json", $inspJson);
            File::put("$revisionDir/review.json", $revJson);

            $consentAssets = [];
            $consentFiles = $request->file('consent', []);
            if (is_array($consentFiles) && count($consentFiles) > 0) {
                $consentDir = "$revisionDir/consent";
                File::ensureDirectoryExists($consentDir);
                foreach (array_values($consentFiles) as $idx => $consentFile) {
                    if ($consentFile === null || ! $consentFile->isValid()) {
                        continue;
                    }
                    $ext = strtolower($consentFile->getClientOriginalExtension() ?: 'bin');
                    $safeName = sprintf('consent-%02d.%s', $idx + 1, preg_replace('/[^a-z0-9]/', '', $ext) ?: 'bin');
                    $consentBytes = File::get($consentFile->getRealPath());
                    File::put("$consentDir/$safeName", $consentBytes);
                    $cKey = "clips/{$ownerId}/{$clipUuid}/revisions/{$version}/consent/{$safeName}";
                    $mime = $consentFile->getMimeType() ?: 'application/octet-stream';
                    $r2->putObject($cKey, $consentBytes, $mime);
                    $consentAssets[] = [
                        'key' => $cKey,
                        'size' => strlen($consentBytes),
                        'sha256' => hash('sha256', $consentBytes),
                    ];
                }
            }

            File::replace("$base/current.json", json_encode([
                'clip_id' => $clipUuid,
                'revision' => $version,
                'status' => 'pending_server_review',
            ], JSON_THROW_ON_ERROR));

            $jsonKeys = [
                'metadata_json' => [
                    'key' => "clips/{$ownerId}/{$clipUuid}/revisions/{$version}/metadata.json",
                    'contents' => $metaJson,
                ],
                'inspection_json' => [
                    'key' => "clips/{$ownerId}/{$clipUuid}/revisions/{$version}/inspection.json",
                    'contents' => $inspJson,
                ],
                'review_json' => [
                    'key' => "clips/{$ownerId}/{$clipUuid}/revisions/{$version}/review.json",
                    'contents' => $revJson,
                ],
            ];
            foreach ($jsonKeys as $jsonDoc) {
                $r2->putObject($jsonDoc['key'], $jsonDoc['contents'], 'application/json');
            }

            $manifestVideoSha = null;
            if ($manifestContents !== null) {
                $decodedManifest = json_decode($manifestContents, true);
                $candidateSha = is_array($decodedManifest) ? ($decodedManifest['integrity']['video_sha256'] ?? null) : null;
                if (is_string($candidateSha) && preg_match('/\A[a-fA-F0-9]{64}\z/', $candidateSha) === 1) {
                    $manifestVideoSha = strtolower($candidateSha);
                }
            }
            $sourceHash = $session->expected_sha256
                ?: (isset($data['video_sha256']) ? strtolower($data['video_sha256']) : null)
                ?: $manifestVideoSha;
            $narrationHash = $narrationSession?->expected_sha256
                ?: (isset($data['narration_sha256']) ? strtolower($data['narration_sha256']) : null);
            DB::transaction(function () use (
                $ownerId,
                $clipUuid,
                $sourceHash,
                $narrationHash,
                $version,
                $metadata,
                $imuStatus,
                $session,
                $narrationSession,
                $imuKey,
                $imuContents,
                $frameTsKey,
                $frameTsContents,
                $manifestKey,
                $manifestSha,
                $jsonKeys,
                $consentAssets,
                $request,
            ): void {
                $clip = Clip::query()->updateOrCreate(
                    ['user_id' => $ownerId, 'uuid' => $clipUuid],
                    ['active_hash' => $version, 'received_at' => now(), 'synthetic' => false]
                );
                $revision = ClipRevision::query()->updateOrCreate(
                    ['clip_id' => $clip->id, 'hash' => $version],
                    [
                        'task_name' => (string) $metadata['task_name'],
                        'narrated' => (bool) $metadata['narrated'],
                        'imu_status' => $imuStatus,
                    ]
                );

                ClipAsset::query()->create([
                    'clip_revision_id' => $revision->id,
                    'asset_type' => 'video',
                    'storage_disk' => 'r2',
                    'object_key' => $session->object_key,
                    'size_bytes' => $session->total_bytes,
                    'sha256' => $sourceHash,
                    'duration_seconds' => (float) $metadata['duration'],
                    'resolution' => (string) $metadata['resolution'],
                    'fps' => isset($metadata['fps']) ? (float) $metadata['fps'] : null,
                ]);

                if ($narrationSession !== null) {
                    ClipAsset::query()->create([
                        'clip_revision_id' => $revision->id,
                        'asset_type' => 'narration_video',
                        'storage_disk' => 'r2',
                        'object_key' => $narrationSession->object_key,
                        'size_bytes' => $narrationSession->total_bytes,
                        'sha256' => $narrationHash,
                        'duration_seconds' => (float) $metadata['duration'],
                    ]);
                }

                ClipAsset::query()->create([
                    'clip_revision_id' => $revision->id,
                    'asset_type' => 'imu_csv',
                    'storage_disk' => 'r2',
                    'object_key' => $imuKey,
                    'size_bytes' => strlen($imuContents),
                    'sha256' => hash('sha256', $imuContents),
                ]);

                if ($frameTsKey !== null && $frameTsContents !== null) {
                    ClipAsset::query()->create([
                        'clip_revision_id' => $revision->id,
                        'asset_type' => 'frame_timestamps_csv',
                        'storage_disk' => 'r2',
                        'object_key' => $frameTsKey,
                        'size_bytes' => strlen($frameTsContents),
                        'sha256' => hash('sha256', $frameTsContents),
                    ]);
                }

                if ($manifestKey !== null) {
                    ClipAsset::query()->create([
                        'clip_revision_id' => $revision->id,
                        'asset_type' => 'manifest_json',
                        'storage_disk' => 'r2',
                        'object_key' => $manifestKey,
                        'size_bytes' => $request->file('manifest')->getSize(),
                        'sha256' => $manifestSha,
                    ]);
                }

                foreach ($jsonKeys as $assetType => $jsonDoc) {
                    ClipAsset::query()->create([
                        'clip_revision_id' => $revision->id,
                        'asset_type' => $assetType,
                        'storage_disk' => 'r2',
                        'object_key' => $jsonDoc['key'],
                        'size_bytes' => strlen($jsonDoc['contents']),
                        'sha256' => hash('sha256', $jsonDoc['contents']),
                    ]);
                }

                foreach ($consentAssets as $cAsset) {
                    ClipAsset::query()->create([
                        'clip_revision_id' => $revision->id,
                        'asset_type' => 'consent_document',
                        'storage_disk' => 'r2',
                        'object_key' => $cAsset['key'],
                        'size_bytes' => $cAsset['size'],
                        'sha256' => $cAsset['sha256'],
                    ]);
                }
            });

            $session->update(['status' => 'completed', 'uploaded_parts' => $parts]);

            return response()->json([
                'clip_id' => $clipUuid,
                'narration_sha256' => $narrationSession?->expected_sha256,
                'revision' => $version,
                'status' => 'pending_server_review',
                'storage' => 'r2',
            ]);
        }

        // Local server_chunks assembly path
        $totalParts = (int) ceil($session->total_bytes / $session->chunk_size);
        $chunkDir = Storage::disk('local')->path("chunks/{$ownerId}/{$session->id}");
        $tempDir = Storage::disk('local')->path("chunks/{$ownerId}/assemble-".Str::uuid());
        File::ensureDirectoryExists($tempDir);

        try {
            $videoPath = $this->assembleParts($chunkDir, $totalParts, "$tempDir/video.mp4");
            $narrationPath = null;
            $narrationDir = null;
            if (! empty($data['narration_session_id'])) {
                $narrationSession = UploadSession::query()
                    ->where('id', $data['narration_session_id'])
                    ->where('user_id', $ownerId)
                    ->firstOrFail();
                $nParts = (int) ceil($narrationSession->total_bytes / $narrationSession->chunk_size);
                $narrationDir = Storage::disk('local')->path("chunks/{$ownerId}/{$narrationSession->id}");
                $narrationPath = $this->assembleParts($narrationDir, $nParts, "$tempDir/narration.mp4");
                $narrationSession->update(['status' => 'completed']);
            }

            $session->update(['status' => 'completed']);

            /** @var SkilledTradeClipController $clipController */
            $clipController = app(SkilledTradeClipController::class);

            return $clipController->ingestFromPaths(
                $request,
                $data,
                $videoPath,
                $narrationPath,
                $imu,
                $indexer
            );
        } finally {
            File::deleteDirectory($tempDir);
            File::deleteDirectory($chunkDir);
            if (isset($narrationDir)) {
                File::deleteDirectory($narrationDir);
            }
        }
    }

    private function assembleParts(string $dir, int $totalParts, string $outputPath): string
    {
        $out = fopen($outputPath, 'wb');
        if (! $out) {
            throw new RuntimeException('Cannot open assembled file');
        }
        try {
            for ($p = 1; $p <= $totalParts; $p++) {
                $part = "$dir/part_{$p}.part";
                abort_unless(File::isFile($part), 422, "Missing part $p.");
                $in = fopen($part, 'rb');
                if (! $in) {
                    throw new RuntimeException("Cannot read part $p");
                }
                stream_copy_to_stream($in, $out);
                fclose($in);
            }
        } finally {
            fclose($out);
        }

        return $outputPath;
    }
}
