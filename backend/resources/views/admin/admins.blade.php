@extends('admin.layout')
@section('title', 'Akun Admin')
@section('content')
@php
    $hasFilter = !empty($filters['q']) || !empty($filters['role']);
    $openCreateModal = $errors->any() && old('_modal', 'create') === 'create';
    $actingAdminId = auth('admin')->id();
@endphp

<div class="kk-dashboard">
    <header class="page-heading">
        <p class="muted">Kelola akun internal panel admin (<strong>Administrator</strong>, <strong>Reviewer</strong>, dan <strong>Observer</strong>) secara terpisah dari akun kontributor Mobile.</p>
        <div class="actions">
            <button type="button" class="primary" data-modal-open="modal-create-admin">
                <svg class="btn-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 5v14M5 12h14"/></svg>
                <span>Tambah Akun Admin</span>
            </button>
        </div>
    </header>

    <div class="kk-stats-grid">
        <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.admins') }}">
            <div>
                <span class="kk-stat-kicker">TOTAL ADMIN</span>
                <strong data-count-to="{{ $stats['total'] }}">{{ number_format($stats['total'], 0, ',', '.') }}</strong>
                <span class="muted">Akun panel web</span>
            </div>
            <span class="kk-stat-icon is-blue" aria-hidden="true">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M12 15v2m-6 4h12a2 2 0 002-2v-6a2 2 0 00-2-2H6a2 2 0 00-2 2v6a2 2 0 002 2zm10-10V7a4 4 0 00-8 0v4h8z"/></svg>
            </span>
        </a>
        <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.admins', ['role' => 'administrator']) }}">
            <div>
                <span class="kk-stat-kicker">ADMINISTRATOR</span>
                <strong data-count-to="{{ $stats['administrator'] }}">{{ number_format($stats['administrator'], 0, ',', '.') }}</strong>
                <span class="muted">Akses penuh sistem</span>
            </div>
            <span class="kk-stat-icon is-indigo" aria-hidden="true">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"/></svg>
            </span>
        </a>
        <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.admins', ['role' => 'reviewer']) }}">
            <div>
                <span class="kk-stat-kicker">REVIEWER</span>
                <strong data-count-to="{{ $stats['reviewer'] }}">{{ number_format($stats['reviewer'], 0, ',', '.') }}</strong>
                <span class="muted">Ulasan &amp; QC rekaman</span>
            </div>
            <span class="kk-stat-icon is-green" aria-hidden="true">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-6 9l2 2 4-4"/></svg>
            </span>
        </a>
        <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.admins', ['role' => 'observer']) }}">
            <div>
                <span class="kk-stat-kicker">OBSERVER</span>
                <strong data-count-to="{{ $stats['observer'] }}">{{ number_format($stats['observer'], 0, ',', '.') }}</strong>
                <span class="muted">Hanya lihat rekaman</span>
            </div>
            <span class="kk-stat-icon is-purple" aria-hidden="true">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"/><path d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z"/></svg>
            </span>
        </a>
    </div>

    <section class="panel">
        <header class="section-heading">
            <div>
                <h2>Daftar Akun Admin</h2>
                <p class="muted">{{ number_format($admins->total(), 0, ',', '.') }} akun ditemukan</p>
            </div>
        </header>

        <form method="get" action="{{ route('admin.admins') }}" class="toolbar-row" style="border-bottom: 1px solid var(--line);">
            <div class="search-wrap">
                <svg class="search-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="11" cy="11" r="8"/><path d="M21 21l-4.35-4.35"/></svg>
                <input type="search" name="q" value="{{ $filters['q'] ?? '' }}" aria-label="Cari email admin" placeholder="Cari email admin..." maxlength="120">
            </div>
            <select name="role" aria-label="Filter role admin">
                <option value="">Semua role</option>
                @foreach($roles as $key => $label)
                    <option value="{{ $key }}" @selected(($filters['role'] ?? '') === $key)>{{ $label }}</option>
                @endforeach
            </select>
            <div class="actions">
                <button class="primary" type="submit">Cari</button>
                @if($hasFilter)<a class="button" href="{{ route('admin.admins') }}">Reset</a>@endif
            </div>
        </form>

        @if($admins->isEmpty())
            <div class="kk-empty-state">
                <div class="kk-empty-icon" aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M12 15v2m-6 4h12a2 2 0 002-2v-6a2 2 0 00-2-2H6a2 2 0 00-2 2v6a2 2 0 002 2zm10-10V7a4 4 0 00-8 0v4h8z"/></svg>
                </div>
                <h3>Tidak ada akun admin</h3>
                <p class="muted">Tidak ada akun admin yang sesuai dengan filter pencarian Anda.</p>
                @if($hasFilter)
                    <a class="button" href="{{ route('admin.admins') }}">Reset Filter</a>
                @endif
            </div>
        @else
            <div class="kk-table-wrap">
                <table class="data">
                    <thead>
                        <tr>
                            <th scope="col">Akun Admin</th>
                            <th scope="col" class="nowrap">Role</th>
                            <th scope="col" class="nowrap">Dibuat</th>
                            <th scope="col" class="col-action nowrap">Tindakan</th>
                        </tr>
                    </thead>
                    <tbody>
                    @foreach($admins as $account)
                        @php
                            $aInitial = strtoupper(substr($account->email, 0, 1));
                            $aName = ucfirst(strtok($account->email, '@') ?: $account->email);
                            $isSelf = $account->id === $actingAdminId;
                        @endphp
                        <tr>
                            <th scope="row">
                                <div class="owner-cell">
                                    <span class="owner-dot" aria-hidden="true">{{ $aInitial }}</span>
                                    <div>
                                        <div class="owner-name">
                                            {{ $aName }}
                                            @if($isSelf)
                                                <span class="badge approved" style="margin-left:6px">Akun Anda</span>
                                            @endif
                                        </div>
                                        <div class="row-meta">{{ $account->email }}</div>
                                    </div>
                                </div>
                            </th>
                            <td class="nowrap">
                                <span class="mobile-label">Role</span>
                                <span class="badge">{{ $roles[$account->role] ?? ucfirst($account->role) }}</span>
                            </td>
                            <td class="nowrap">
                                <span class="mobile-label">Dibuat</span>
                                <span class="muted">{{ optional($account->created_at)->timezone('Asia/Makassar')->format('d M Y') ?? '-' }}</span>
                            </td>
                            <td class="col-action nowrap">
                                <div class="actions" style="justify-content:flex-end">
                                    <button type="button" class="btn-sm" data-modal-open="modal-edit-admin-{{ $account->id }}">Edit</button>
                                    @if(!$isSelf)
                                        <form method="post" action="{{ route('admin.admins.destroy', $account) }}" onsubmit="return confirm('Hapus akun admin {{ $account->email }}?')">
                                            @csrf
                                            @method('DELETE')
                                            <button type="submit" class="btn-sm" aria-label="Hapus {{ $account->email }}">Hapus</button>
                                        </form>
                                    @endif
                                </div>
                            </td>
                        </tr>
                    @endforeach
                    </tbody>
                </table>
            </div>
        @endif
        {{ $admins->links('admin.partials.pagination') }}
    </section>
</div>

{{-- Modal: Tambah Akun Admin --}}
<div id="modal-create-admin" class="kk-modal-backdrop @if($openCreateModal) is-open @endif" role="dialog" aria-modal="true" aria-labelledby="modal-create-admin-title" @if(!$openCreateModal) hidden @endif>
    <div class="kk-modal">
        <header class="kk-modal-head">
            <div class="kk-modal-title-wrap">
                <span class="kk-stat-icon is-blue" aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M16 21v-2a4 4 0 00-4-4H5a4 4 0 00-4 4v2"/><circle cx="8.5" cy="7" r="4"/><path d="M20 8v6M23 11h-6"/></svg>
                </span>
                <div>
                    <h2 id="modal-create-admin-title">Tambah Akun Admin</h2>
                    <p class="muted">Buat akun akses panel web (Administrator, Reviewer, atau Observer).</p>
                </div>
            </div>
            <button type="button" class="kk-modal-close" data-modal-close aria-label="Tutup">&times;</button>
        </header>

        <form method="post" class="kk-modal-form" action="{{ route('admin.admins.store') }}">
            @csrf
            <input type="hidden" name="_modal" value="create">
            <div class="kk-field-row">
                <div class="kk-field">
                    <label for="create-admin-email">Alamat email</label>
                    <input id="create-admin-email" name="email" value="{{ old('_modal') === 'create' ? old('email') : '' }}" type="email" placeholder="admin@kamerakita.com" maxlength="254" required>
                    @if(old('_modal') === 'create')@error('email')<span class="field-error">{{ $message }}</span>@enderror @endif
                </div>
                <div class="kk-field">
                    <label for="create-admin-role">Role Admin</label>
                    <select id="create-admin-role" name="role" required>
                        @foreach($roles as $key => $label)
                            <option value="{{ $key }}" @selected((old('_modal') === 'create' ? old('role', 'reviewer') : 'reviewer') === $key)>{{ $label }}</option>
                        @endforeach
                    </select>
                    @if(old('_modal') === 'create')@error('role')<span class="field-error">{{ $message }}</span>@enderror @endif
                </div>
            </div>

            <div class="kk-field-row">
                <div class="kk-field">
                    <label for="create-admin-password">Kata sandi</label>
                    <input id="create-admin-password" name="password" type="password" autocomplete="new-password" placeholder="Min. 12 karakter" minlength="12" required>
                </div>
                <div class="kk-field">
                    <label for="create-admin-password-confirm">Konfirmasi sandi</label>
                    <input id="create-admin-password-confirm" name="password_confirmation" type="password" autocomplete="new-password" placeholder="Ulangi kata sandi" minlength="12" required>
                </div>
            </div>
            @if(old('_modal') === 'create')@error('password')<span class="field-error">{{ $message }}</span>@enderror @endif

            <footer class="kk-modal-foot">
                <button type="button" class="button" data-modal-close>Batal</button>
                <button type="submit" class="primary">Simpan Akun Admin</button>
            </footer>
        </form>
    </div>
</div>

{{-- Modals: Edit Akun Admin --}}
@foreach($admins as $account)
    @php $isEditOpen = $errors->any() && old('_modal') === 'edit-'.$account->id; @endphp
    <div id="modal-edit-admin-{{ $account->id }}" class="kk-modal-backdrop @if($isEditOpen) is-open @endif" role="dialog" aria-modal="true" aria-labelledby="modal-edit-admin-title-{{ $account->id }}" @if(!$isEditOpen) hidden @endif>
        <div class="kk-modal">
            <header class="kk-modal-head">
                <div class="kk-modal-title-wrap">
                    <span class="kk-stat-icon is-indigo" aria-hidden="true">
                        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M11 4H4a2 2 0 00-2 2v14a2 2 0 002 2h14a2 2 0 002-2v-7"/><path d="M18.5 2.5a2.121 2.121 0 013 3L12 15l-4 1 1-4 9.5-9.5z"/></svg>
                    </span>
                    <div>
                        <h2 id="modal-edit-admin-title-{{ $account->id }}">Edit Akun Admin</h2>
                        <p class="muted">{{ $account->email }}</p>
                    </div>
                </div>
                <button type="button" class="kk-modal-close" data-modal-close aria-label="Tutup">&times;</button>
            </header>

            <form method="post" class="kk-modal-form" action="{{ route('admin.admins.update', $account) }}">
                @csrf
                @method('PUT')
                <input type="hidden" name="_modal" value="edit-{{ $account->id }}">
                <div class="kk-field-row">
                    <div class="kk-field">
                        <label for="edit-admin-email-{{ $account->id }}">Alamat email</label>
                        <input id="edit-admin-email-{{ $account->id }}" name="email" value="{{ $isEditOpen ? old('email') : $account->email }}" type="email" maxlength="254" required>
                        @if($isEditOpen)@error('email')<span class="field-error">{{ $message }}</span>@enderror @endif
                    </div>
                    <div class="kk-field">
                        <label for="edit-admin-role-{{ $account->id }}">Role Admin</label>
                        <select id="edit-admin-role-{{ $account->id }}" name="role" required>
                            @foreach($roles as $key => $label)
                                <option value="{{ $key }}" @selected(($isEditOpen ? old('role') : $account->role) === $key)>{{ $label }}</option>
                            @endforeach
                        </select>
                        @if($isEditOpen)@error('role')<span class="field-error">{{ $message }}</span>@enderror @endif
                    </div>
                </div>

                <div class="kk-field-row">
                    <div class="kk-field">
                        <label for="edit-admin-password-{{ $account->id }}">Kata sandi baru (opsional)</label>
                        <input id="edit-admin-password-{{ $account->id }}" name="password" type="password" autocomplete="new-password" placeholder="Kosongkan jika tetap" minlength="12">
                    </div>
                    <div class="kk-field">
                        <label for="edit-admin-password-confirm-{{ $account->id }}">Konfirmasi sandi baru</label>
                        <input id="edit-admin-password-confirm-{{ $account->id }}" name="password_confirmation" type="password" autocomplete="new-password" placeholder="Ulangi kata sandi baru" minlength="12">
                    </div>
                </div>
                @if($isEditOpen)@error('password')<span class="field-error">{{ $message }}</span>@enderror @endif

                <footer class="kk-modal-foot">
                    <button type="button" class="button" data-modal-close>Batal</button>
                    <button type="submit" class="primary">Perbarui Akun</button>
                </footer>
            </form>
        </div>
    </div>
@endforeach
@endsection
