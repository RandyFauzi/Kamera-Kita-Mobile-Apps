<?php

namespace App\Services;

use App\Models\Clip;
use App\Models\ClipRevision;
use Illuminate\Support\Str;

class ClipFilename
{
    /**
     * Build a clean, standardized dataset stem:
     *   {YYYYMMDD}_{task}_{device}_{id8}
     *
     * Example: 20261225_drawing_iphone13_8f82ef99
     *
     * @param  array<string, mixed>|null  $metadata
     */
    public static function stem(Clip $clip, ClipRevision $revision, ?array $metadata = null): string
    {
        $date = ($clip->received_at ?? now())
            ->copy()
            ->setTimezone('Asia/Makassar')
            ->format('Ymd');

        $taskSlug = Str::slug((string) ($revision->task_name ?: ($metadata['task_name'] ?? 'clip')), '-');
        $taskSlug = substr($taskSlug !== '' ? $taskSlug : 'clip', 0, 32);
        $taskSlug = rtrim($taskSlug, '-') ?: 'clip';

        $deviceRaw = is_array($metadata) && is_scalar($metadata['device'] ?? null)
            ? (string) $metadata['device']
            : '';
        $deviceSlug = Str::slug($deviceRaw, '-');
        $deviceSlug = substr($deviceSlug, 0, 24);
        $deviceSlug = rtrim($deviceSlug, '-');

        $id8 = strtolower(substr(preg_replace('/[^a-zA-Z0-9]/', '', (string) $clip->uuid) ?: '00000000', 0, 8));

        $parts = [$date, $taskSlug];
        if ($deviceSlug !== '') {
            $parts[] = $deviceSlug;
        }
        $parts[] = $id8;

        return implode('_', $parts);
    }

    public static function forArtifact(string $stem, string $artifact): string
    {
        return match ($artifact) {
            'original', 'video', 'original_video' => "{$stem}.mp4",
            'narration', 'narration_video' => "{$stem}_narrated.mp4",
            'imu', 'imu_csv' => "{$stem}_imu.csv",
            'frame_timestamps', 'frame_timestamps_csv' => "{$stem}_frame_timestamps.csv",
            'manifest', 'manifest_json' => "{$stem}_manifest.json",
            'metadata', 'metadata_json' => "{$stem}_metadata.json",
            'inspection', 'inspection_json' => "{$stem}_inspection.json",
            'review', 'review_json' => "{$stem}_review.json",
            'bundle', 'zip' => "{$stem}.zip",
            default => "{$stem}_{$artifact}",
        };
    }
}
