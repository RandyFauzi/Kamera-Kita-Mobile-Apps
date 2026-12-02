<?php

namespace App\Http\Controllers;

use App\Models\User;
use App\Services\AdminAudit;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rules\Password;
use Illuminate\View\View;

class AdminContributorController extends Controller
{
    public function index(): View
    {
        Gate::authorize('manage', User::class);
        $contributors = User::withCount('clips')->orderBy('name')->orderBy('id')->paginate(20);

        return view('admin.contributors', compact('contributors'));
    }

    public function store(Request $request, AdminAudit $audit): RedirectResponse
    {
        Gate::authorize('manage', User::class);
        $request->merge(['email' => strtolower($request->string('email')->toString())]);
        $data = $request->validate([
            'name' => 'required|string|max:120',
            'email' => 'required|email|max:254|unique:users,email',
            'password' => ['required', 'string', 'max:255', 'confirmed', Password::min(12)],
        ], [
            'name.required' => 'Isi nama kontributor.',
            'email.required' => 'Isi alamat email.',
            'email.email' => 'Alamat email tidak valid.',
            'email.unique' => 'Email sudah digunakan oleh akun Mobile.',
            'password.required' => 'Isi kata sandi.',
            'password.min' => 'Gunakan minimal 12 karakter.',
            'password.confirmed' => 'Konfirmasi kata sandi belum cocok.',
        ]);

        DB::transaction(function () use ($data, $request, $audit): void {
            $user = User::create($data);
            $audit->record($request->user('admin'), 'contributor.created', 'user', $user->id);
        }, 3);

        return redirect()->route('admin.contributors')->with('status', 'Akun kontributor dibuat.');
    }

    public function update(Request $request, User $user, AdminAudit $audit): RedirectResponse
    {
        Gate::authorize('manage', User::class);
        $active = (bool) $request->validate(['active' => 'required|boolean'])['active'];

        DB::transaction(function () use ($user, $active, $request, $audit): void {
            $account = User::whereKey($user->id)->lockForUpdate()->firstOrFail();
            if ($account->active === $active) {
                return;
            }

            $account->update(['active' => $active]);
            if (! $active) {
                $account->tokens()->delete();
            }
            $audit->record($request->user('admin'), $active ? 'contributor.activated' : 'contributor.suspended', 'user', $account->id);
        }, 3);

        return back()->with('status', $active ? 'Akun diaktifkan.' : 'Akun ditangguhkan dan token dicabut.');
    }
}
