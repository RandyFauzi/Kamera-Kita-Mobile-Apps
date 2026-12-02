<?php

namespace App\Http\Controllers;

use App\Services\ClipIndexer;
use App\Services\ImuCsv;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use RuntimeException;
use Throwable;

class SkilledTradeClipController extends Controller
{
    public function store(Request $request, ImuCsv $imu, ClipIndexer $indexer)
    {
        $owner = $request->user();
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
        $metadata = json_decode($data['metadata'], true, 32, JSON_THROW_ON_ERROR);
        validator((array) $metadata, [
            'task_name' => 'required|string|max:120', 'category' => 'required|string|max:120',
            'workplace_type' => 'required|string|max:120', 'country' => 'required|string|max:120',
            'recorder_role' => 'required|string|max:120', 'device' => 'required|string|max:180',
            'resolution' => 'required|string', 'fps' => 'nullable|numeric', 'duration' => 'required|numeric',
            'narrated' => 'required|boolean',
        ])->validate();
        $narration = $request->file('narration_video');
        abort_unless((bool) $metadata['narrated'] === ($narration !== null), 422,
            'Narrated metadata and narration_video must match.');
        if ($request->routeIs('mobile.clips.narrated')) {
            abort_unless($narration, 422, 'Missing narrated video.');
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
            $sources = ['video.mp4' => $request->file('video'), 'imu.csv' => $request->file('sensor'),
                'manifest.json' => $request->file('manifest')];
            $hashes = [];
            foreach (array_filter($sources) as $name => $upload) {
                $hashes[$name] = hash_file('sha256', $upload->getRealPath());
            }
            if (is_dir("$base/source")) {
                abort_unless(json_decode(File::get("$base/source/hashes.json"), true) == $hashes, 409, 'Source differs for this clip ID.');
            } else {
                File::ensureDirectoryExists("$stage/source");
                foreach (array_filter($sources) as $name => $upload) {
                    if (! copy($upload->getRealPath(), "$stage/source/$name")) {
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
            if ($narration) {
                $narrationHash = hash_file('sha256', $narration->getRealPath());
                $parts[] = 'narrated-'.$narrationHash;
                $path = "narrations/$narrationHash.mp4";
                File::ensureDirectoryExists("$base/narrations");
                if (! is_file("$base/$path")) {
                    if (! copy($narration->getRealPath(), "$stage/voice.mp4") || ! rename("$stage/voice.mp4", "$base/$path")) {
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
