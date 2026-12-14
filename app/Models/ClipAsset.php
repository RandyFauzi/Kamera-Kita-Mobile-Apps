<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class ClipAsset extends Model
{
    public $timestamps = false;

    protected $fillable = [
        'clip_revision_id',
        'asset_type',
        'storage_disk',
        'object_key',
        'size_bytes',
        'sha256',
        'duration_seconds',
        'resolution',
        'fps',
        'created_at',
    ];

    protected function casts(): array
    {
        return [
            'size_bytes' => 'integer',
            'duration_seconds' => 'float',
            'fps' => 'float',
            'created_at' => 'immutable_datetime',
        ];
    }

    public function revision(): BelongsTo
    {
        return $this->belongsTo(ClipRevision::class, 'clip_revision_id');
    }
}
