<?php

namespace App\Console\Commands;

use Illuminate\Console\Command;
use Illuminate\Database\Connection;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;
use PDO;
use RuntimeException;

class ImportMobileSqlite extends Command
{
    protected $signature = 'mobile:import-sqlite {snapshot : Salinan SQLite yang dibuat saat layanan berhenti} {--write : Simpan data ke database tujuan}';

    protected $description = 'Memindahkan data Mobile dari snapshot SQLite ke database MySQL atau MariaDB yang kosong';

    private const TABLES = [
        'users' => 'id',
        'password_reset_tokens' => 'email',
        'personal_access_tokens' => 'id',
        'admin_users' => 'id',
        'clips' => 'id',
        'clip_revisions' => 'id',
        'qc_reviews' => 'id',
        'audit_events' => 'id',
        'failed_jobs' => 'id',
    ];

    public function handle(): int
    {
        $snapshot = realpath($this->argument('snapshot'));
        if ($snapshot === false || ! is_file($snapshot) || ! is_readable($snapshot)) {
            $this->error('Snapshot SQLite tidak ditemukan atau tidak bisa dibaca.');

            return self::FAILURE;
        }

        $target = DB::connection();
        if (! in_array($target->getDriverName(), ['mysql', 'mariadb'], true)) {
            $this->error('Koneksi tujuan harus MySQL atau MariaDB.');

            return self::FAILURE;
        }

        $source = DB::build([
            'driver' => 'sqlite',
            'database' => $snapshot,
            'prefix' => '',
            'options' => [PDO::SQLITE_ATTR_OPEN_FLAGS => PDO::SQLITE_OPEN_READONLY],
        ]);

        try {
            $source->transaction(function () use ($source, $target): void {
                $target->transaction(function () use ($source, $target): void {
                    $counts = $this->inspect($source, $target);
                    foreach ($counts as $table => $count) {
                        if ($this->option('write') && $count > 0) {
                            foreach ($source->table($table)->lazyById(250, self::TABLES[$table])->chunk(250) as $batch) {
                                $target->table($table)->insert($batch->map(fn (object $row) => (array) $row)->all());
                            }
                            if ($target->table($table)->count() !== $count) {
                                throw new RuntimeException("Jumlah baris tabel {$table} tidak cocok.");
                            }
                        }
                        $this->line("{$table}: {$count} baris");
                    }
                });
            });
        } catch (QueryException $exception) {
            $this->error('Transfer gagal. Periksa koneksi, data yang bentrok, atau foreign key. SQLSTATE: '.($exception->errorInfo[0] ?? 'tidak tersedia'));

            return self::FAILURE;
        } catch (RuntimeException $exception) {
            $this->error($exception->getMessage());

            return self::FAILURE;
        }

        $this->info($this->option('write') ? 'Transfer data selesai.' : 'Pemeriksaan selesai. Gunakan --write untuk menyalin data.');

        return self::SUCCESS;
    }

    private function inspect(Connection $source, Connection $target): array
    {
        $sourceSchema = $source->getSchemaBuilder();
        $targetSchema = $target->getSchemaBuilder();
        if (! $sourceSchema->hasTable('users') || ! $sourceSchema->hasTable('personal_access_tokens')) {
            throw new RuntimeException('Snapshot ini tidak memiliki tabel akun dan token Mobile.');
        }
        if (! $targetSchema->hasColumn('users', 'height_cm')) {
            throw new RuntimeException('Jalankan migrasi profil Laravel pada database tujuan terlebih dahulu.');
        }
        if (($sourceSchema->hasTable('jobs') && $source->table('jobs')->exists())
            || ($sourceSchema->hasTable('job_batches') && $source->table('job_batches')->where('pending_jobs', '>', 0)->exists())) {
            throw new RuntimeException('Selesaikan pekerjaan dalam antrean sebelum membuat snapshot.');
        }

        $counts = [];
        foreach (self::TABLES as $table => $key) {
            $sourceExists = $sourceSchema->hasTable($table);
            $targetExists = $targetSchema->hasTable($table);
            if ($targetExists && $target->table($table)->exists()) {
                throw new RuntimeException("Tabel tujuan {$table} sudah berisi data.");
            }
            if (! $sourceExists) {
                continue;
            }
            if (! $targetExists) {
                throw new RuntimeException("Tabel tujuan {$table} belum dimigrasikan.");
            }

            $sourceColumns = $sourceSchema->getColumnListing($table);
            $targetColumns = $targetSchema->getColumnListing($table);
            if ($table === 'users' && ! in_array('height_cm', $sourceColumns, true)) {
                $targetColumns = array_diff($targetColumns, ['height_cm']);
            }
            if (! in_array($key, $sourceColumns, true)
                || array_diff($sourceColumns, $targetColumns)
                || array_diff($targetColumns, $sourceColumns)) {
                throw new RuntimeException("Skema tabel {$table} berbeda. Periksa versi kedua database.");
            }
            $counts[$table] = $source->table($table)->count();
        }

        return $counts;
    }
}
