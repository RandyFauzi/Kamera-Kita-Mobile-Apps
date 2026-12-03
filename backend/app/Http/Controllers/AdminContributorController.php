<?php

namespace App\Http\Controllers;

use App\Models\User;
use App\Services\AdminAudit;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Rules\Password;
use Illuminate\View\View;

class AdminContributorController extends Controller
{
    public function index(Request $request): View
    {
        Gate::authorize('manage', User::class);
        $filters = $request->validate([
            'q' => 'nullable|string|max:120',
            'role' => ['nullable', Rule::in(array_keys(User::ROLES))],
            'status' => 'nullable|in:active,suspended',
        ]);

        $query = User::withCount('clips');
        if (! empty($filters['q'])) {
            $term = '%'.strtr(mb_strtolower($filters['q']), ['!' => '!!', '%' => '!%', '_' => '!_']).'%';
            $query->where(function ($search) use ($term): void {
                $search->whereRaw("lower(name) like ? escape '!'", [$term])
                    ->orWhereRaw("lower(email) like ? escape '!'", [$term]);
            });
        }
        if (! empty($filters['role'])) {
            $query->where('role', $filters['role']);
        }
        if (($filters['status'] ?? '') === 'active') {
            $query->where('active', true);
        } elseif (($filters['status'] ?? '') === 'suspended') {
            $query->where('active', false);
        }

        $contributors = $query->orderBy('name')->orderBy('id')->paginate(20)->withQueryString();
        $stats = [
            'total' => User::query()->count(),
            'household' => User::query()->where('role', 'worker_household')->count(),
            'industrial' => User::query()->where('role', 'worker_industrial')->count(),
            'active' => User::query()->where('active', true)->count(),
        ];
        $roles = User::ROLES;

        return view('admin.contributors', compact('contributors', 'filters', 'stats', 'roles'));
    }

    public function store(Request $request, AdminAudit $audit): RedirectResponse
    {
        Gate::authorize('manage', User::class);
        $request->merge(['email' => strtolower($request->string('email')->toString())]);
        $data = $request->validate([
            'name' => 'required|string|max:120',
            'email' => 'required|email|max:254|unique:users,email',
            'role' => ['sometimes', 'required', Rule::in(array_keys(User::ROLES))],
            'password' => ['required', 'string', 'max:255', 'confirmed', Password::min(12)],
        ], [
            'name.required' => 'Isi nama kontributor.',
            'email.required' => 'Isi alamat email.',
            'email.email' => 'Alamat email tidak valid.',
            'email.unique' => 'Email sudah digunakan oleh akun Mobile.',
            'role.in' => 'Pilih role worker yang valid.',
            'password.required' => 'Isi kata sandi.',
            'password.min' => 'Gunakan minimal 12 karakter.',
            'password.confirmed' => 'Konfirmasi kata sandi belum cocok.',
        ]);

        $data['role'] = $data['role'] ?? 'worker_industrial';

        DB::transaction(function () use ($data, $request, $audit): void {
            $user = User::create($data);
            $audit->record($request->user('admin'), 'contributor.created', 'user', $user->id, [
                'role' => $user->role,
            ]);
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
