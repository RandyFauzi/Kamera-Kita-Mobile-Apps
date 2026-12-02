<?php

namespace App\Policies;

use App\Models\AdminUser;

class UserPolicy
{
    public function manage(AdminUser $admin): bool
    {
        return $admin->role === 'administrator';
    }
}
