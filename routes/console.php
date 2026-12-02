<?php

use App\Models\AdminUser;
use App\Models\User;
use App\Services\ClipIndexer;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Str;
use Illuminate\Validation\Rules\Password;

Artisan::command('mobile:account-create {email} {name}', function (): int {
    $data = ['name' => $this->argument('name'), 'email' => strtolower($this->argument('email'))];
    $data['password'] = $this->secret('Kata sandi akun Mobile');
    $validator = Validator::make($data, [
        'name' => 'required|string|max:120',
        'email' => 'required|email|max:254|unique:users,email',
        'password' => ['required', 'string', 'max:255', Password::min(12)],
    ]);
    if ($validator->fails()) {
        foreach ($validator->errors()->all() as $message) {
            $this->error($message);
        }

        return 1;
    }
    User::query()->create($validator->validated());
    $this->info('Akun Mobile dibuat.');

    return 0;
})->purpose('Membuat akun pilot di database Mobile');

Artisan::command('mobile:account-disable {email}', function (): int {
    $user = User::query()->where('email', strtolower($this->argument('email')))->first();
    if (! $user) {
        $this->error('Akun Mobile tidak ditemukan.');

        return 1;
    }
    DB::transaction(function () use ($user): void {
        $user->update(['active' => false]);
        $user->tokens()->delete();
    });
    $this->info('Akun dinonaktifkan dan token dicabut.');

    return 0;
})->purpose('Menonaktifkan akun Mobile');

Artisan::command('mobile:clips', function (): void {
    $disk = Storage::disk('local');
    $files = glob($disk->path('clips/*/*/current.json')) ?: [];
    $this->table(['ID akun', 'ID klip', 'Revisi aktif', 'Status'], array_map(function (string $file): array {
        $clip = json_decode(file_get_contents($file), true, flags: JSON_THROW_ON_ERROR);

        return [basename(dirname($file, 2)), $clip['clip_id'], $clip['revision'], $clip['status']];
    }, $files));
})->purpose('Memeriksa klip yang sudah diterima oleh backend Mobile');

Artisan::command('mobile:admin-create {email} {--role=administrator}', function (): int {
    $validator = Validator::make([
        'email' => strtolower(trim($this->argument('email'))),
        'password' => $this->secret('Kata sandi admin Mobile'),
        'role' => $this->option('role'),
    ], [
        'email' => 'required|email|max:254|unique:admin_users,email',
        'password' => ['required', 'string', 'max:255', Password::min(12)],
        'role' => 'required|in:administrator,reviewer,observer',
    ]);
    if ($validator->fails()) {
        foreach ($validator->errors()->all() as $message) {
            $this->error($message);
        }

        return 1;
    }

    AdminUser::create($validator->validated());
    $this->info('Akun admin Mobile dibuat.');

    return 0;
})->purpose('Membuat admin Mobile dengan kata sandi yang dimasukkan secara privat');

Artisan::command('mobile:clips-index {--owner=} {--clip=} {--synthetic}', function (ClipIndexer $indexer): int {
    $owner = $this->option('owner');
    $clip = $this->option('clip');
    $synthetic = $this->option('synthetic');
    if (($owner !== null && ! preg_match('/\A[1-9][0-9]*\z/', $owner))
        || ($clip !== null && ! Str::isUuid($clip))
        || ($synthetic && ($owner === null || $clip === null))) {
        $this->error('Gunakan ID pemilik dan UUID yang valid. --synthetic memerlukan --owner dan --clip.');

        return 1;
    }

    $path = Storage::disk('local')->path('clips/'.($owner ?? '*').'/'.($clip === null ? '*' : strtolower($clip)));
    $folders = glob($path, GLOB_ONLYDIR) ?: [];
    $indexed = 0;
    $failed = 0;
    foreach ($folders as $folder) {
        $id = basename(dirname($folder));
        $uuid = basename($folder);
        if (! ctype_digit($id) || ! Str::isUuid($uuid) || is_link($folder)) {
            continue;
        }

        $lock = fopen("$folder/.lock", 'c');
        if ($lock === false) {
            $this->error("$id/$uuid: kunci arsip tidak dapat dibuka.");
            $failed++;

            continue;
        }
        try {
            if (! flock($lock, LOCK_EX)) {
                throw new RuntimeException('Kunci arsip tidak tersedia.');
            }
            $warnings = $indexer->sync((int) $id, $uuid, synthetic: $synthetic);
            $indexed++;
            foreach ($warnings as $warning) {
                $this->warn("$id/$uuid: $warning");
                $failed++;
            }
        } catch (Throwable $exception) {
            $failed++;
            $this->error("$id/$uuid: ".$exception->getMessage());
        } finally {
            fclose($lock);
        }
    }

    $this->info("$indexed klip diindeks, $failed masalah arsip.");

    return $failed > 0 || (($owner !== null || $clip !== null) && $indexed === 0) ? 1 : 0;
})->purpose('Mengindeks ulang arsip privat Mobile yang telah dipublikasikan');
