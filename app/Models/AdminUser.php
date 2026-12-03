<?php

namespace App\Models;

use Illuminate\Foundation\Auth\User as Authenticatable;

class AdminUser extends Authenticatable
{
    public const ROLES = [
        'administrator' => 'Administrator',
        'reviewer' => 'Reviewer',
        'observer' => 'Observer',
    ];

    protected $fillable = ['email', 'password', 'role'];

    protected $hidden = ['password'];

    protected function casts(): array
    {
        return ['password' => 'hashed'];
    }
}
