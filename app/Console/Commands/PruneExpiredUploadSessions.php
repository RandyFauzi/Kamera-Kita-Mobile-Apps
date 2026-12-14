<?php

namespace App\Console\Commands;

use App\Models\UploadSession;
use App\Services\R2StorageService;
use Illuminate\Console\Command;
use Throwable;

class PruneExpiredUploadSessions extends Command
{
    protected $signature = 'uploads:prune-expired {--days=2 : Delete expired/abandoned sessions older than N days}';

    protected $description = 'Abort expired R2 multipart uploads and prune stale upload_sessions rows.';

    public function handle(R2StorageService $r2): int
    {
        $days = max(1, (int) $this->option('days'));
        $cutoff = now()->subDays($days);

        $stale = UploadSession::query()
            ->where('status', 'uploading')
            ->where('expires_at', '<', $cutoff)
            ->get();

        $aborted = 0;
        if ($r2->isConfigured()) {
            foreach ($stale as $session) {
                if ($session->storage_disk === 'r2' && ! empty($session->provider_upload_id)) {
                    try {
                        $r2->abortMultipartUpload($session->object_key, $session->provider_upload_id);
                        $aborted++;
                    } catch (Throwable) {
                        // Ignore already-completed or already-aborted multipart uploads on R2.
                    }
                }
            }
        }

        $deleted = UploadSession::query()
            ->where(function ($q) use ($cutoff): void {
                $q->where('expires_at', '<', $cutoff)
                    ->orWhere(function ($completed) use ($cutoff): void {
                        $completed->where('status', 'completed')->where('updated_at', '<', $cutoff);
                    });
            })
            ->delete();

        $this->info("Aborted {$aborted} R2 multipart upload(s); pruned {$deleted} upload session row(s).");

        return self::SUCCESS;
    }
}
