<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class QcReview extends Model
{
    public const LABELS = [
        'pending' => 'Menunggu QC',
        'approved' => 'Lulus',
        'revision_requested' => 'Perlu revisi',
        'rejected' => 'Ditolak',
    ];

    public $timestamps = false;

    protected $guarded = ['id'];

    protected function casts(): array
    {
        return ['created_at' => 'immutable_datetime'];
    }

    public function reviewer(): BelongsTo
    {
        return $this->belongsTo(AdminUser::class, 'admin_user_id');
    }
}
