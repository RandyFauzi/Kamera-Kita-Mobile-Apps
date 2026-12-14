<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class UploadSession extends Model
{
    use HasUuids;

    public $incrementing = false;
    protected $keyType = 'string';

    protected $fillable = [
        'id',
        'user_id',
        'clip_uuid',
        'asset_type',
        'storage_disk',
        'object_key',
        'provider_upload_id',
        'total_bytes',
        'chunk_size',
        'uploaded_parts',
        'expected_sha256',
        'status',
        'expires_at',
    ];

    protected function casts(): array
    {
        return [
            'total_bytes' => 'integer',
            'chunk_size' => 'integer',
            'uploaded_parts' => 'array',
            'expires_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
