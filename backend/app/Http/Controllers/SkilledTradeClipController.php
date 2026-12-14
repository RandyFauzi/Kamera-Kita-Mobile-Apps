<?php

namespace App\Http\Controllers;

use App\Models\Clip;
use App\Models\QcReview;
use App\Services\ClipIndexer;
use App\Services\ImuCsv;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use RuntimeException;
use Throwable;

class SkilledTradeClipController extends Controller
{
    public function index(Request $request)
    {
        $owner = $request->user();
        $ownerId = $owner->getKey();

        $latestReviews = DB::table('qc_reviews')
            ->selectRaw('clip_revision_id, max(id) as latest_id')
            ->groupBy('clip_revision_id');

        $rows = Clip::query()
            ->where('clips.user_id', $ownerId)
            ->join('clip_revisions', function ($join): void {
                $join->on('clip_revisions.clip_id', '=', 'clips.id')
                    ->on('clip_revisions.hash', '=', 'clips.active_hash');
            })
            ->leftJoinSub($latestReviews, 'latest_reviews', function ($join): void {
                $join->on('latest_reviews.clip_revision_id', '=', 'clip_revisions.id');
            })
            ->leftJoin('qc_reviews', 'qc_reviews.id', '=', 'latest_reviews.latest_id')
            ->orderByDesc('clips.received_at')
            ->get([
                'clips.uuid',
                'clips.active_hash',
                'clips.received_at',
                'clip_revisions.task_name',
                'clip_revisions.narrated',
                DB::raw("coalesce(qc_reviews.decision, 'pending') as qc_status"),
                'qc_reviews.reason',
            ]);

        $approvedSeconds = 0.0;
        $uploadedSeconds = 0.0;
        $rejectedSeconds = 0.0;

        $clips = $rows->map(function ($row) use ($ownerId, &$approvedSeconds, &$uploadedSeconds, &$rejectedSeconds): array {
            $uuid = strtolower((string) $row->uuid);
            $metaPath = Storage::disk('local')->path("clips/$ownerId/$uuid/revisions/{$row->active_hash}/metadata.json");
            $duration = 0.0;
            if (File::isFile($metaPath)) {
                $meta = json_decode(File::get($metaPath), true);
                if (is_array($meta) && isset($meta['duration'])) {
                    $duration = (float) $meta['duration'];
                }
            }

            $uploadedSeconds += $duration;
            if ($row->qc_status === 'approved') {
                $approvedSeconds += $duration;
            } elseif ($row->qc_status === 'rejected') {
                $rejectedSeconds += $duration;
            }

            return [
                'clip_id' => $uuid,
                'task_name' => $row->task_name,
                'narrated' => (bool) $row->narrated,
                'qc_status' => $row->qc_status,
                'qc_label' => QcReview::LABELS[$row->qc_status] ?? 'Menunggu review',
                'reason' => $row->reason,
                'duration_seconds' => $duration,
                'received_at' => $row->received_at?->toIso8601String(),
            ];
        })->values();

        return response()->json([
            'clips' => $clips,
            'summary' => [
                'total_clips' => $clips->count(),
                'approved_seconds' => $approvedSeconds,
                'uploaded_seconds' => $uploadedSeconds,
                'rejected_seconds' => $rejectedSeconds,
            ],
        ]);
    }
    public function initChunk(Request $request)
    {
        $data = $request->validate([
            'clip_id' => 'required|uuid',
            'file_type' => 'required|in:video,narration_video',
            'total_size' => 'required|integer|min:1',
            'total_chunks' => 'required|integer|min:1|max:5000',
        ]);

        $owner = $request->user()->getKey();
        $uploadId = (string) Str::uuid();
        $dir = Storage::disk('local')->path("chunks/$owner/$uploadId");
        File::ensureDirectoryExists($dir);
        $this->json("$dir/meta.json", [
            'clip_id' => strtolower($data['clip_id']),
            'file_type' => $data['file_type'],
            'total_size' => (int) $data['total_size'],
            'total_chunks' => (int) $data['total_chunks'],
        ]);

        return response()->json(['upload_id' => $uploadId, 'chunk_size' => 2097152]);
    }

    public function uploadChunk(Request $request, string $uploadId)
    {
        $data = $request->validate([
            'index' => 'required|integer|min:0|max:4999',
            'chunk' => 'required|file|max:8192',
        ]);

        $owner = $request->user()->getKey();
        $dir = Storage::disk('local')->path("chunks/$owner/$uploadId");
        abort_unless(File::isFile("$dir/meta.json"), 404, 'Upload session not found.');
        $meta = json_decode(File::get("$dir/meta.json"), true, flags: JSON_THROW_ON_ERROR);
        $index = (int) $data['index'];
        abort_unless($index < (int) $meta['total_chunks'], 422, 'Invalid chunk index.');

        $target = "$dir/chunk_$index.part";
        if (! copy($request->file('chunk')->getRealPath(), $target)) {
            throw new RuntimeException('Cannot store chunk');
        }

        return response()->json(['received_index' => $index]);
    }

    public function completeChunks(Request $request, ImuCsv $imu, ClipIndexer $indexer)
    {
        $owner = $request->user();
        $data = $request->validate([
            'clip_id' => 'required|uuid',
            'metadata' => 'required|json|max:16384',
            'inspection' => 'required|json|max:32768',
            'review' => 'required|json|max:16384',
            'video_upload_id' => 'required|uuid',
            'narration_upload_id' => 'nullable|uuid',
            'sensor' => 'required|file|mimetypes:text/plain,text/csv,application/csv|max:524288',
            'manifest' => 'nullable|file|max:256',
            'consent' => 'sometimes|array|max:32',
            'consent.*' => 'file|mimes:pdf,jpg,jpeg,png|max:20480',
        ]);

        $ownerId = $owner->getKey();
        $tempDir = Storage::disk('local')->path("chunks/$ownerId/assemble-".Str::uuid());
        File::ensureDirectoryExists($tempDir);
        $videoChunkDir = Storage::disk('local')->path("chunks/$ownerId/{$data['video_upload_id']}");
        $narrationChunkDir = ! empty($data['narration_upload_id'])
            ? Storage::disk('local')->path("chunks/$ownerId/{$data['narration_upload_id']}")
            : null;

        try {
            $videoPath = $this->assembleChunks($videoChunkDir, "$tempDir/video.mp4");
            $narrationPath = $narrationChunkDir !== null
                ? $this->assembleChunks($narrationChunkDir, "$tempDir/narration.mp4")
                : null;

            return $this->ingestClip(
                $request,
                $data,
                $videoPath,
                $narrationPath,
                $imu,
                $indexer
            );
        } finally {
            File::deleteDirectory($tempDir);
            File::deleteDirectory($videoChunkDir);
            if ($narrationChunkDir !== null) {
                File::deleteDirectory($narrationChunkDir);
            }
        }
    }

    private function assembleChunks(string $chunkDir, string $outputPath): string
    {
        abort_unless(File::isFile("$chunkDir/meta.json"), 404, 'Chunk session missing.');
        $meta = json_decode(File::get("$chunkDir/meta.json"), true, flags: JSON_THROW_ON_ERROR);
        $totalChunks = (int) ($meta['total_chunks'] ?? 0);
        abort_unless($totalChunks > 0, 422, 'Invalid chunk metadata.');

        $out = fopen($outputPath, 'wb');
        if (! $out) {
            throw new RuntimeException('Cannot open assembled output file');
        }
        try {
            for ($i = 0; $i < $totalChunks; $i++) {
                $part = "$chunkDir/chunk_$i.part";
                abort_unless(File::isFile($part), 422, "Missing chunk $i.");
                $in = fopen($part, 'rb');
                if (! $in) {
                    throw new RuntimeException("Cannot read chunk $i");
                }
                stream_copy_to_stream($in, $out);
                fclose($in);
            }
        } finally {
            fclose($out);
        }

        return $outputPath;
    }

    public function store(Request $request, ImuCsv $imu, ClipIndexer $indexer)
    {
        $data = $request->validate([
            'clip_id' => 'required|uuid', 'metadata' => 'required|json|max:16384',
            'inspection' => 'required|json|max:32768', 'review' => 'required|json|max:16384',
            'video' => 'required|file|mimetypes:video/mp4,application/mp4',
            'narration_video' => 'nullable|file|mimetypes:video/mp4,application/mp4',
            'sensor' => 'required|file|mimetypes:text/plain,text/csv,application/csv|max:524288',
            'manifest' => 'nullable|file|max:256',
            'consent' => 'sometimes|array|max:32',
            'consent.*' => 'file|mimes:pdf,jpg,jpeg,png|max:20480',
        ]);

        return $this->ingestClip(
            $request,
            $data,
            $request->file('video')->getRealPath(),
            $request->file('narration_video')?->getRealPath(),
            $imu,
            $indexer
        );
    }

    public function ingestFromPaths(
        Request $request,
        array $data,
        string $videoPath,
        ?string $narrationPath,
        ImuCsv $imu,
        ClipIndexer $indexer
    ) {
        return $this->ingestClip($request, $data, $videoPath, $narrationPath, $imu, $indexer);
    }

    private function ingestClip(
        Request $request,
        array $data,
        string $videoPath,
        ?string $narrationPath,
        ImuCsv $imu,
        ClipIndexer $indexer
    ) {
        $owner = $request->user();
        $metadata = json_decode($data['metadata'], true, 32, JSON_THROW_ON_ERROR);
        validator((array) $metadata, [
            'task_name' => 'required|string|max:120', 'category' => 'required|string|max:120',
            'workplace_type' => 'required|string|max:120', 'country' => 'required|string|max:120',
            'recorder_role' => 'required|string|max:120', 'device' => 'required|string|max:180',
            'resolution' => 'required|string', 'fps' => 'nullable|numeric', 'duration' => 'required|numeric',
            'narrated' => 'required|boolean',
        ])->validate();
        abort_unless((bool) $metadata['narrated'] === ($narrationPath !== null), 422,
            'Narrated metadata and narration_video must match.');
        if ($request->routeIs('mobile.clips.narrated')) {
            abort_unless($narrationPath !== null, 422, 'Missing narrated video.');
        }
        foreach (['review', 'inspection'] as $field) {
            abort_unless(is_object(json_decode($data[$field])), 422, "$field must be an object.");
        }
        $id = strtolower($data['clip_id']);
        $base = Storage::disk('local')->path("clips/{$owner->getKey()}/$id");
        [$imuStatus, $imuError] = $imu->inspect($request->file('sensor')->getRealPath());
        if ($imuStatus === 'unchecked') {
            throw new RuntimeException($imuError);
        }
        abort_unless($imuStatus === 'valid', 422, $imuError);
        File::ensureDirectoryExists($base);
        $lock = fopen("$base/.lock", 'c');
        if (! $lock || ! flock($lock, LOCK_EX)) {
            throw new RuntimeException('Cannot lock clip directory');
        }
        $stage = "$base/.incoming-".Str::uuid();
        try {
            File::ensureDirectoryExists($stage);
            $sources = array_filter([
                'video.mp4' => $videoPath,
                'imu.csv' => $request->file('sensor')->getRealPath(),
                'manifest.json' => $request->file('manifest')?->getRealPath(),
            ]);
            $hashes = [];
            foreach ($sources as $name => $sourcePath) {
                $hashes[$name] = hash_file('sha256', $sourcePath);
            }
            if (is_dir("$base/source")) {
                abort_unless(json_decode(File::get("$base/source/hashes.json"), true) == $hashes, 409, 'Source differs for this clip ID.');
            } else {
                File::ensureDirectoryExists("$stage/source");
                foreach ($sources as $name => $sourcePath) {
                    if (! copy($sourcePath, "$stage/source/$name")) {
                        throw new RuntimeException('Cannot stage source file');
                    }
                }
                $this->json("$stage/source/hashes.json", $hashes);
                if (! rename("$stage/source", "$base/source")) {
                    throw new RuntimeException('Cannot publish source');
                }
            }
            $revision = "$stage/revision";
            File::ensureDirectoryExists($revision);
            $this->json("$revision/metadata.json", $metadata);
            foreach (['inspection', 'review'] as $name) {
                $this->json("$revision/$name.json", json_decode($data[$name], true, 32, JSON_THROW_ON_ERROR));
            }
            $parts = [];
            foreach (['metadata', 'inspection', 'review'] as $name) {
                $parts[] = hash_file('sha256', "$revision/$name.json");
            }
            $narrationHash = null;
            if ($narrationPath !== null) {
                $narrationHash = hash_file('sha256', $narrationPath);
                $parts[] = 'narrated-'.$narrationHash;
                $path = "narrations/$narrationHash.mp4";
                File::ensureDirectoryExists("$base/narrations");
                if (! is_file("$base/$path")) {
                    if (! copy($narrationPath, "$stage/voice.mp4") || ! rename("$stage/voice.mp4", "$base/$path")) {
                        throw new RuntimeException('Cannot publish narrated MP4');
                    }
                }
                $this->json("$revision/media.json", ['video' => $path, 'sha256' => $narrationHash]);
            }
            foreach ($request->file('consent', []) as $upload) {
                $hash = hash_file('sha256', $upload->getRealPath());
                $parts[] = $hash;
                File::ensureDirectoryExists("$revision/consent");
                if (! copy($upload->getRealPath(), "$revision/consent/$hash.".$upload->guessExtension())) {
                    throw new RuntimeException('Cannot stage consent form');
                }
            }
            $version = hash('sha256', implode(':', $parts));
            File::ensureDirectoryExists("$base/revisions");
            if (! is_dir("$base/revisions/$version") && ! rename($revision, "$base/revisions/$version")) {
                throw new RuntimeException('Cannot publish revision');
            }
            File::replace("$base/current.json", json_encode(['clip_id' => $id, 'revision' => $version, 'status' => 'pending_server_review'], JSON_THROW_ON_ERROR));

            try {
                $warnings = $indexer->sync($owner->getKey(), $id, $imuStatus);
                if ($warnings !== []) {
                    logger()->warning('Some Mobile archive revisions could not be indexed.', ['clip' => $id, 'errors' => $warnings]);
                }
            } catch (Throwable $exception) {
                report($exception);
            }

            return response()->json(['clip_id' => $id, 'narration_sha256' => $narrationHash, 'revision' => $version, 'status' => 'pending_server_review']);
        } finally {
            File::deleteDirectory($stage);
            flock($lock, LOCK_UN);
            fclose($lock);
        }
    }

    public function show(Request $request, string $clip)
    {
        $owner = $request->user()->getKey();
        $pointer = Storage::disk('local')->path("clips/$owner/".strtolower($clip).'/current.json');
        abort_unless(File::isFile($pointer), 404);

        return response()->json(json_decode(File::get($pointer), true, flags: JSON_THROW_ON_ERROR));
    }

    private function json(string $path, mixed $payload): void
    {
        if (File::put($path, json_encode($payload, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE | JSON_THROW_ON_ERROR)) === false) {
            throw new RuntimeException('Cannot write clip data');
        }
    }
}
