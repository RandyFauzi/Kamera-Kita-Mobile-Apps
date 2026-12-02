<?php

namespace App\Services;

use Illuminate\Support\Facades\Storage;
use RuntimeException;

class ClipArchive
{
    public function base(int $ownerId, string $uuid): string
    {
        $root = Storage::disk('local')->path('');
        $path = str_replace('\\', '/', realpath($root) ?: $root);

        return rtrim($path, '/')."/clips/$ownerId/$uuid";
    }

    public function file(string $base, string $relative): ?string
    {
        $base = rtrim(str_replace('\\', '/', $base), '/');
        $path = realpath("$base/$relative");

        return $path !== false && is_file($path) && str_replace('\\', '/', $path) === "$base/$relative"
            ? $path
            : null;
    }

    public function json(string $base, string $relative): array
    {
        $path = $this->file($base, $relative);
        if ($path === null) {
            throw new RuntimeException("Berkas arsip tidak tersedia ($relative).");
        }

        $data = json_decode(file_get_contents($path), true, 64, JSON_THROW_ON_ERROR);
        if (! is_array($data)) {
            throw new RuntimeException("Format arsip tidak valid ($relative).");
        }

        return $data;
    }

    public function narration(string $base, string $hash): ?string
    {
        if (! is_file("$base/revisions/$hash/media.json")) {
            return null;
        }

        $media = $this->json($base, "revisions/$hash/media.json");
        $sha = $media['sha256'] ?? '';
        if (! is_string($sha) || ! preg_match('/\A[a-f0-9]{64}\z/', $sha)
            || ($media['video'] ?? null) !== "narrations/$sha.mp4") {
            throw new RuntimeException('Referensi video narasi tidak valid.');
        }

        return "narrations/$sha.mp4";
    }

    public function consentNames(string $base, string $hash): array
    {
        $files = glob("$base/revisions/$hash/consent/*") ?: [];

        return array_values(array_filter(array_map('basename', $files), fn (string $name): bool => preg_match('/\A[a-f0-9]{64}\.(pdf|jpg|jpeg|png)\z/', $name)
            && $this->file($base, "revisions/$hash/consent/$name") !== null
        ));
    }
}
