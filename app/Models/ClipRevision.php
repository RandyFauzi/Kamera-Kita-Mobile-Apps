<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasOne;

class ClipRevision extends Model
{
    public $timestamps = false;

    protected $guarded = ['id'];

    protected function casts(): array
    {
        return ['narrated' => 'boolean'];
    }

    public function latestReview(): HasOne
    {
        return $this->hasOne(QcReview::class)->latestOfMany();
    }
}
