<?php

namespace App\Http\Controllers;

use App\Models\AdminUser;
use App\Models\QcReview;
use App\Models\User;
use App\Services\AdminAudit;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Rules\Password;
use Illuminate\View\View;

class AdminAccountController extends Controller
{
    public function index(Request $request): View
    {
        Gate::authorize('manage', User::class);

        $filters = $request->validate([
            'q' => 'nullable|string|max:120',
            'role' => ['nullable', Rule::in(array_keys(AdminUser::ROLES))],
        ]);

        $query = AdminUser::query();
        if (! empty($filters['q'])) {
            $term = '%'.strtr(mb_strtolower($filters['q']), ['!' => '!!', '%' => '!%', '_' => '!_']).'%';
            $query->whereRaw("lower(email) like ? escape '!'", [$term]);
        }
        if (! empty($filters['role'])) {
            $query->where('role', $filters['role']);
        }

        $admins = $query->orderBy('email')->orderBy('id')->paginate(20)->withQueryString();
        $stats = [
            'total' => AdminUser::query()->count(),
            'administrator' => AdminUser::query()->where('role', 'administrator')->count(),
            'reviewer' => AdminUser::query()->where('role', 'reviewer')->count(),
            'observer' => AdminUser::query()->where('role', 'observer')->count(),
        ];
        $roles = AdminUser::ROLES;

        return view('admin.admins', compact('admins', 'filters', 'stats', 'roles'));
    }

    public function store(Request $request, AdminAudit $audit): RedirectResponse
    {
        Gate::authorize('manage', User::class);
        $request->merge(['email' => strtolower($request->string('email')->toString())]);

        $data = $request->validate([
            'email' => 'required|email|max:254|unique:admin_users,email',
            'role' => ['required', Rule::in(array_keys(AdminUser::ROLES))],
            'password' => ['required', 'string', 'max:255', 'confirmed', Password::min(12)],
        ], [
            'email.required' => 'Isi alamat email admin.',
            'email.email' => 'Alamat email tidak valid.',
            'email.unique' => 'Email sudah terdaftar sebagai akun admin.',
            'role.in' => 'Pilih role admin yang valid.',
            'password.required' => 'Isi kata sandi.',
            'password.min' => 'Gunakan minimal 12 karakter.',
            'password.confirmed' => 'Konfirmasi kata sandi belum cocok.',
        ]);

        DB::transaction(function () use ($data, $request, $audit): void {
            $account = AdminUser::create($data);
            $audit->record($request->user('admin'), 'admin.created', 'admin_user', $account->id, [
                'email' => $account->email,
                'role' => $account->role,
            ]);
        }, 3);

        return redirect()->route('admin.admins')->with('status', 'Akun admin berhasil dibuat.');
    }

    public function update(Request $request, AdminUser $adminUser, AdminAudit $audit): RedirectResponse
    {
        Gate::authorize('manage', User::class);
        $request->merge(['email' => strtolower($request->string('email')->toString())]);

        $data = $request->validate([
            'email' => ['required', 'email', 'max:254', Rule::unique('admin_users', 'email')->ignore($adminUser->id)],
            'role' => ['required', Rule::in(array_keys(AdminUser::ROLES))],
            'password' => ['nullable', 'string', 'max:255', 'confirmed', Password::min(12)],
        ], [
            'email.required' => 'Isi alamat email admin.',
            'email.email' => 'Alamat email tidak valid.',
            'email.unique' => 'Email sudah terdaftar sebagai akun admin.',
            'role.in' => 'Pilih role admin yang valid.',
            'password.min' => 'Gunakan minimal 12 karakter.',
            'password.confirmed' => 'Konfirmasi kata sandi belum cocok.',
        ]);

        $actingAdmin = $request->user('admin');
        if ($actingAdmin && $actingAdmin->id === $adminUser->id && $data['role'] !== 'administrator') {
            return back()->withInput()->withErrors([
                'role' => 'Anda tidak dapat menurunkan role akun Anda sendiri.',
            ]);
        }

        if ($adminUser->role === 'administrator' && $data['role'] !== 'administrator') {
            $adminCount = AdminUser::query()->where('role', 'administrator')->count();
            if ($adminCount <= 1) {
                return back()->withInput()->withErrors([
                    'role' => 'Tidak dapat mengubah role administrator terakhir.',
                ]);
            }
        }

        $payload = [
            'email' => $data['email'],
            'role' => $data['role'],
        ];
        if (! empty($data['password'])) {
            $payload['password'] = $data['password'];
        }

        DB::transaction(function () use ($adminUser, $payload, $request, $audit): void {
            $account = AdminUser::whereKey($adminUser->id)->lockForUpdate()->firstOrFail();
            $account->update($payload);
            $audit->record($request->user('admin'), 'admin.updated', 'admin_user', $account->id, [
                'email' => $account->email,
                'role' => $account->role,
                'password_changed' => array_key_exists('password', $payload),
            ]);
        }, 3);

        return redirect()->route('admin.admins')->with('status', 'Akun admin berhasil diperbarui.');
    }

    public function destroy(Request $request, AdminUser $adminUser, AdminAudit $audit): RedirectResponse
    {
        Gate::authorize('manage', User::class);

        $actingAdmin = $request->user('admin');
        if ($actingAdmin && $actingAdmin->id === $adminUser->id) {
            return back()->withErrors([
                'admin' => 'Tidak dapat menghapus akun admin yang sedang digunakan.',
            ]);
        }

        if ($adminUser->role === 'administrator' && AdminUser::query()->where('role', 'administrator')->count() <= 1) {
            return back()->withErrors([
                'admin' => 'Tidak dapat menghapus administrator terakhir.',
            ]);
        }

        if (QcReview::query()->where('admin_user_id', $adminUser->id)->exists()) {
            return back()->withErrors([
                'admin' => 'Akun admin tidak dapat dihapus karena memiliki riwayat ulasan QC.',
            ]);
        }

        DB::transaction(function () use ($adminUser, $request, $audit): void {
            $account = AdminUser::whereKey($adminUser->id)->lockForUpdate()->firstOrFail();
            $email = $account->email;
            $id = $account->id;
            $account->delete();
            $audit->record($request->user('admin'), 'admin.deleted', 'admin_user', $id, [
                'email' => $email,
            ]);
        }, 3);

        return redirect()->route('admin.admins')->with('status', 'Akun admin berhasil dihapus.');
    }
}
