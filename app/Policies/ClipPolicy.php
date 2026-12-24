<?php

namespace App\Policies;

use App\Models\AdminUser;
use App\Models\Clip;

class ClipPolicy
{
    public function viewAny(AdminUser $admin): bool
    {
        return in_array($admin->role, ['administrator', 'reviewer', 'observer'], true);
    }

    public function view(AdminUser $admin, Clip $clip): bool
    {
        return $this->viewAny($admin);
    }

    public function reviewAny(AdminUser $admin): bool
    {
        return in_array($admin->role, ['administrator', 'reviewer'], true);
    }

    public function download(AdminUser $admin, Clip $clip): bool
    {
        return $this->reviewAny($admin);
    }

    public function review(AdminUser $admin, Clip $clip): bool
    {
        return $this->download($admin, $clip);
    }

    public function deleteAny(AdminUser $admin): bool
    {
        return $admin->role === 'administrator';
    }

    public function delete(AdminUser $admin, Clip $clip): bool
    {
        return $this->deleteAny($admin);
    }
}
