<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class SkilledTradeTask extends Model
{
    public const DOMAINS = [
        'household' => 'Household',
        'industrial' => 'Industrial',
    ];

    public const CATEGORIES = [
        'Repairs and DIY',
        'Textile and craft arts',
        'Professional trades and industrial',
        'Hobbies and arts',
        'Technology and computing',
        'Specialised professional',
    ];

    protected $fillable = [
        'domain',
        'task_name',
        'category',
        'description',
        'team_name',
        'estimated_minutes',
        'max_duration_minutes',
        'video_preview_url',
        'steps',
        'donts',
        'active',
        'sort_order',
    ];

    protected function casts(): array
    {
        return [
            'estimated_minutes' => 'integer',
            'max_duration_minutes' => 'integer',
            'steps' => 'array',
            'donts' => 'array',
            'active' => 'boolean',
            'sort_order' => 'integer',
        ];
    }

    public function toMobilePayload(): array
    {
        return [
            'id' => (string) $this->id,
            'domain' => $this->domain ?? 'industrial',
            'task_name' => $this->task_name,
            'category' => $this->category,
            'description' => $this->description,
            'estimated_minutes' => $this->estimated_minutes,
            'max_duration_minutes' => $this->max_duration_minutes,
            'team_name' => $this->team_name,
            'video_preview_url' => $this->video_preview_url,
            'steps' => $this->steps ?? [],
            'donts' => $this->donts ?? [],
        ];
    }
}
