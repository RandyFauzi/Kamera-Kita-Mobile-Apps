<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Laravel\Sanctum\PersonalAccessToken;

class MobileAuthController extends Controller
{
    public function login(Request $request)
    {
        $data = $request->validate(['email' => 'required|email|max:254', 'password' => 'required|string|max:255']);
        $user = User::query()->where('email', strtolower($data['email']))->first();
        abort_unless($user && $user->active && Hash::check($data['password'], $user->password), 401, 'Email atau kata sandi salah.');

        $token = DB::transaction(function () use ($user) {
            $account = User::whereKey($user->id)->lockForUpdate()->first();
            abort_unless($account?->active && $account->password === $user->password, 401, 'Email atau kata sandi salah.');

            return $account->createToken('kamerakita-mobile', ['*'], now()->addMinutes(config('mobile.token_minutes')));
        }, 3);

        return response()->json(['token' => $token->plainTextToken, 'user' => $user->only('id', 'name', 'email')]);
    }

    public function me(Request $request)
    {
        return response()->json(['user' => $request->user()->only('id', 'name', 'email')]);
    }

    public function logout(Request $request)
    {
        $token = $request->user()->currentAccessToken();
        abort_unless($token instanceof PersonalAccessToken, 401);
        $token->delete();

        return response()->noContent();
    }
}
