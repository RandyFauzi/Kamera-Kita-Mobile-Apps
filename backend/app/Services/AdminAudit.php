<?php

namespace App\Services;

use App\Models\AdminUser;
use Illuminate\Support\Facades\DB;

class AdminAudit
{
    public function record(AdminUser $admin, string $action, string $subject, int $id, array $details = []): void
    {
        DB::table('audit_events')->insert([
            'admin_user_id' => $admin->id,
            'action' => $action,
            'subject_type' => $subject,
            'subject_id' => $id,
            'details' => json_encode($details, JSON_THROW_ON_ERROR),
            'created_at' => now(),
        ]);
    }
}
