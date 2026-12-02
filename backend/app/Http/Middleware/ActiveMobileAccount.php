<?php

namespace App\Http\Middleware;

use App\Models\User;
use Closure;
use Illuminate\Http\Request;
use Laravel\Sanctum\PersonalAccessToken;
use Symfony\Component\HttpFoundation\Response;

class ActiveMobileAccount
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();
        abort_unless($user instanceof User && $user->currentAccessToken() instanceof PersonalAccessToken, 401);
        abort_unless($user->active, 403, 'Akun Mobile tidak aktif.');

        return $next($request);
    }
}
