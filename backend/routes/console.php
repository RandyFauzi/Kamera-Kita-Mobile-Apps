<?php

use App\Models\User;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Facades\Validator;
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
