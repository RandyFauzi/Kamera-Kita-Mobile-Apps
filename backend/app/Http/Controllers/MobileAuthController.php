<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\ValidationException;
use Laravel\Sanctum\PersonalAccessToken;

class MobileAuthController extends Controller
{
    private const PROFILE_FIELDS = ['id', 'name', 'email', 'role', 'height_cm'];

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

        return response()->json(['token' => $token->plainTextToken, 'user' => $user->only(self::PROFILE_FIELDS)]);
    }

    public function me(Request $request)
    {
        return response()->json(['user' => $request->user()->only(self::PROFILE_FIELDS)]);
    }

    public function updateMe(Request $request)
    {
        if (! $request->hasAny(['name', 'height_cm'])) {
            throw ValidationException::withMessages([
                'profile' => 'Isi nama atau tinggi badan yang ingin diperbarui.',
            ]);
        }

        $input = $request->only(['name', 'height_cm']);
        if (array_key_exists('name', $input) && is_string($input['name'])) {
            $input['name'] = trim($input['name']);
        }

        $validated = Validator::make($input, [
            'name' => ['sometimes', 'required', 'string', 'max:120'],
            'height_cm' => ['sometimes', 'nullable', 'integer', 'between:50,250'],
        ])->validate();

        $user = $request->user();
        $user->update($validated);

        return response()->json(['user' => $user->fresh()->only(self::PROFILE_FIELDS)]);
    }

    public function logout(Request $request)
    {
        $token = $request->user()->currentAccessToken();
        abort_unless($token instanceof PersonalAccessToken, 401);
        $token->delete();

        return response()->noContent();
    }
}
