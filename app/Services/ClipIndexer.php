<?php

namespace App\Services;

use App\Models\Clip;
use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use JsonException;
use RuntimeException;

class ClipIndexer
{
    public function __construct(private ClipArchive $archive, private ImuCsv $imu) {}

    // The caller holds the archive's ingest lock while reading its published pointer.
    public function sync(int $ownerId, string $uuid, ?string $validatedImu = null, bool $synthetic = false): array
    {
        if (! Str::isUuid($uuid) || ! User::whereKey($ownerId)->exists()) {
            throw new RuntimeException('Identitas arsip atau pemilik tidak valid.');
        }

        $base = $this->archive->base($ownerId, $uuid);
        $pointer = $this->archive->json($base, 'current.json');
        $active = $pointer['revision'] ?? null;
        if (($pointer['clip_id'] ?? null) !== $uuid || ! is_string($active)
            || ! preg_match('/\A[a-f0-9]{64}\z/', $active)
            || $this->archive->file($base, 'source/video.mp4') === null) {
            throw new RuntimeException('Referensi arsip aktif atau video asli tidak lengkap.');
        }

        $imuPath = $this->archive->file($base, 'source/imu.csv');
        $imuStatus = $imuPath === null ? 'unchecked' : ($validatedImu ?? $this->imu->inspect($imuPath)[0]);
        $revisions = [];
        $warnings = [];

        foreach (glob("$base/revisions/*", GLOB_ONLYDIR) ?: [] as $directory) {
            $hash = basename($directory);
            if (! preg_match('/\A[a-f0-9]{64}\z/', $hash)) {
                continue;
            }

            try {
                $metadata = $this->archive->json($base, "revisions/$hash/metadata.json");
                $this->archive->json($base, "revisions/$hash/inspection.json");
                $this->archive->json($base, "revisions/$hash/review.json");
                $narration = $this->archive->narration($base, $hash);
                $title = $metadata['task_name'] ?? null;
                if (! is_string($title) || trim($title) === '') {
                    throw new RuntimeException('Judul tugas pada metadata tidak valid.');
                }
                if (($narration !== null && $this->archive->file($base, $narration) === null)
                    || ((bool) ($metadata['narrated'] ?? false) !== ($narration !== null))) {
                    throw new RuntimeException('Video narasi tidak lengkap.');
                }

                $revisions[$hash] = [
                    'task_name' => Str::limit($title, 120, ''),
                    'narrated' => $narration !== null,
                    'imu_status' => $imuStatus,
                ];
            } catch (JsonException|RuntimeException $exception) {
                $warnings[] = "Revisi $hash: ".$exception->getMessage();
            }
        }

        if (! isset($revisions[$active])) {
            throw new RuntimeException('Revisi aktif belum lengkap atau rusak.');
        }

        DB::transaction(function () use ($ownerId, $uuid, $active, $base, $revisions, $synthetic): void {
            $clip = Clip::firstOrNew(['user_id' => $ownerId, 'uuid' => $uuid]);
            if (! $clip->exists) {
                clearstatcache();
                $clip->received_at = CarbonImmutable::createFromTimestamp(
                    filemtime($this->archive->file($base, 'source/hashes.json') ?? "$base/current.json")
                );
            }
            $clip->active_hash = $active;
            $clip->synthetic = $synthetic || $clip->synthetic;
            $clip->save();

            foreach ($revisions as $hash => $fields) {
                $clip->revisions()->updateOrCreate(['hash' => $hash], $fields);
            }
        }, 3);

        return $warnings;
    }
}
