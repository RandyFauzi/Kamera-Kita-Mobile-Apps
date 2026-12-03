@extends('admin.layout')
@section('title', 'Kontributor')
@section('content')
@php
    $hasFilter = !empty($filters['q']) || !empty($filters['role']) || !empty($filters['status']);
    $openCreateModal = $errors->hasAny(['name', 'email', 'role', 'password']);
@endphp

<div class="kk-dashboard">
    <header class="page-heading">
        <p class="muted">Kelola akses akun kontributor (<strong>Worker Household</strong> &amp; <strong>Worker Industrial</strong>) untuk aplikasi Mobile.</p>
        <div class="actions">
            <button type="button" class="primary" data-modal-open="modal-create-pilot">
                <svg class="btn-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 5v14M5 12h14"/></svg>
                <span>Buat Akun Pilot</span>
            </button>
        </div>
    </header>

    {{-- Stat Cards (Crisp SVG Icons Only) --}}
    <div class="kk-stats-grid">
        <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.contributors') }}">
            <div>
                <span class="kk-stat-kicker">TOTAL WORKER</span>
                <strong data-count-to="{{ $stats['total'] }}">{{ number_format($stats['total'], 0, ',', '.') }}</strong>
                <span class="muted">Akun terdaftar</span>
            </div>
            <span class="kk-stat-icon is-blue" aria-hidden="true">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z"/></svg>
            </span>
        </a>
        <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.contributors', ['role' => 'worker_household']) }}">
            <div>
                <span class="kk-stat-kicker">WORKER HOUSEHOLD</span>
                <strong data-count-to="{{ $stats['household'] }}">{{ number_format($stats['household'], 0, ',', '.') }}</strong>
                <span class="muted">Tugas domestik</span>
            </div>
            <span class="kk-stat-icon is-indigo" aria-hidden="true">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0h6"/></svg>
            </span>
        </a>
        <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.contributors', ['role' => 'worker_industrial']) }}">
            <div>
                <span class="kk-stat-kicker">WORKER INDUSTRIAL</span>
                <strong data-count-to="{{ $stats['industrial'] }}">{{ number_format($stats['industrial'], 0, ',', '.') }}</strong>
                <span class="muted">Tugas bengkel &amp; teknis</span>
            </div>
            <span class="kk-stat-icon is-purple" aria-hidden="true">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M14.7 6.3a1 1 0 000 1.4l1.6 1.6a1 1 0 001.4 0l3.77-3.77a6 6 0 01-7.94 7.94l-6.91 6.91a2.12 2.12 0 01-3-3l6.91-6.91a6 6 0 017.94-7.94l-3.76 3.76z"/></svg>
            </span>
        </a>
        <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.contributors', ['status' => 'active']) }}">
            <div>
                <span class="kk-stat-kicker">AKUN AKTIF</span>
                <strong data-count-to="{{ $stats['active'] }}">{{ number_format($stats['active'], 0, ',', '.') }}</strong>
                <span class="badge approved">Dapat unggah</span>
            </div>
            <span class="kk-stat-icon is-green" aria-hidden="true">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 6L9 17l-5-5"/></svg>
            </span>
        </a>
    </div>

    {{-- Full-width Contributor Table --}}
    <section class="panel">
        <header class="section-heading">
            <div>
                <h2>Daftar Akun Kontributor</h2>
                <p class="muted">{{ number_format($contributors->total(), 0, ',', '.') }} akun ditemukan</p>
            </div>
        </header>

        <form method="get" action="{{ route('admin.contributors') }}" class="toolbar-row" style="border-bottom: 1px solid var(--line);">
            <div class="search-wrap">
                <svg class="search-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="11" cy="11" r="8"/><path d="M21 21l-4.35-4.35"/></svg>
                <input type="search" name="q" value="{{ $filters['q'] ?? '' }}" aria-label="Cari nama atau email" placeholder="Cari nama atau email kontributor..." maxlength="120">
            </div>
            <select name="role" aria-label="Filter role worker">
                <option value="">Semua role</option>
                @foreach($roles as $key => $label)
                    <option value="{{ $key }}" @selected(($filters['role'] ?? '') === $key)>{{ $label }}</option>
                @endforeach
            </select>
            <select name="status" aria-label="Filter status akun">
                <option value="">Semua status</option>
                <option value="active" @selected(($filters['status'] ?? '') === 'active')>Aktif</option>
                <option value="suspended" @selected(($filters['status'] ?? '') === 'suspended')>Ditangguhkan</option>
            </select>
            <div class="actions">
                <button class="primary" type="submit">Cari</button>
                @if($hasFilter)<a class="button" href="{{ route('admin.contributors') }}">Reset</a>@endif
            </div>
        </form>

        @if($contributors->isEmpty())
            <div class="kk-empty-state">
                <div class="kk-empty-icon" aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z"/></svg>
                </div>
                <h3>Belum ada akun kontributor</h3>
                <p class="muted">
                    @if($hasFilter)
                        Tidak ada akun yang sesuai dengan filter pencarian Anda.
                    @else
                        Gunakan tombol <strong>+ Buat Akun Pilot</strong> di kanan atas untuk menambahkan akun Worker Household atau Worker Industrial.
                    @endif
                </p>
                @if($hasFilter)
                    <a class="button" href="{{ route('admin.contributors') }}">Reset Filter</a>
                @endif
            </div>
        @else
            <div class="kk-table-wrap">
                <table class="data">
                    <thead>
                        <tr>
                            <th scope="col">Kontributor</th>
                            <th scope="col" class="nowrap">Role</th>
                            <th scope="col" class="nowrap">Klip</th>
                            <th scope="col" class="nowrap">Status</th>
                            <th scope="col" class="col-action nowrap">Tindakan</th>
                        </tr>
                    </thead>
                    <tbody>
                    @foreach($contributors as $person)
                        @php $pInitial = strtoupper(substr($person->name, 0, 1)); @endphp
                        <tr>
                            <th scope="row">
                                <div class="owner-cell">
                                    <span class="owner-dot" aria-hidden="true">{{ $pInitial }}</span>
                                    <div>
                                        <div class="owner-name">{{ $person->name }}</div>
                                        <div class="row-meta">
                                            {{ $person->email }}
                                            @if($person->height_cm) · {{ $person->height_cm }} cm @endif
                                        </div>
                                    </div>
                                </div>
                            </th>
                            <td class="nowrap">
                                <span class="mobile-label">Role</span>
                                <span class="badge">{{ $roles[$person->role ?? 'worker_industrial'] ?? 'Worker Industrial' }}</span>
                            </td>
                            <td class="nowrap"><span class="mobile-label">Klip</span><span class="badge">{{ $person->clips_count }} klip</span></td>
                            <td class="nowrap"><span class="mobile-label">Status</span><span class="badge {{ $person->active ? 'approved' : 'rejected' }}">{{ $person->active ? 'Aktif' : 'Ditangguhkan' }}</span></td>
                            <td class="col-action nowrap">
                                <form method="post" action="{{ route('admin.contributors.update', $person) }}">
                                    @csrf
                                    @method('PATCH')
                                    <input type="hidden" name="active" value="{{ $person->active ? 0 : 1 }}">
                                    <button type="submit" class="btn-sm" aria-label="{{ $person->active ? 'Tangguhkan' : 'Aktifkan' }} {{ $person->name }}">{{ $person->active ? 'Tangguhkan' : 'Aktifkan' }}</button>
                                </form>
                            </td>
                        </tr>
                    @endforeach
                    </tbody>
                </table>
            </div>
        @endif
        {{ $contributors->links('admin.partials.pagination') }}
    </section>
</div>

{{-- Modern Modal: Buat Akun Pilot --}}
<div id="modal-create-pilot" class="kk-modal-backdrop @if($openCreateModal) is-open @endif" role="dialog" aria-modal="true" aria-labelledby="modal-pilot-title" @if(!$openCreateModal) hidden @endif>
    <div class="kk-modal">
        <header class="kk-modal-head">
            <div class="kk-modal-title-wrap">
                <span class="kk-stat-icon is-blue" aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M16 21v-2a4 4 0 00-4-4H5a4 4 0 00-4 4v2"/><circle cx="8.5" cy="7" r="4"/><path d="M20 8v6M23 11h-6"/></svg>
                </span>
                <div>
                    <h2 id="modal-pilot-title">Buat Akun Pilot</h2>
                    <p class="muted">Pilih role worker (Household atau Industrial) untuk aplikasi Mobile.</p>
                </div>
            </div>
            <button type="button" class="kk-modal-close" data-modal-close aria-label="Tutup">&times;</button>
        </header>

        <form method="post" class="kk-modal-form" action="{{ route('admin.contributors.store') }}">
            @csrf
            <div class="kk-field-row">
                <div class="kk-field">
                    <label for="name">Nama lengkap</label>
                    <input id="name" name="name" value="{{ old('name') }}" placeholder="Contoh: Budi Santoso" maxlength="120" required>
                    @error('name')<span class="field-error">{{ $message }}</span>@enderror
                </div>
                <div class="kk-field">
                    <label for="role">Role Akun</label>
                    <select id="role" name="role" required>
                        @foreach($roles as $key => $label)
                            <option value="{{ $key }}" @selected(old('role', 'worker_industrial') === $key)>{{ $label }}</option>
                        @endforeach
                    </select>
                    @error('role')<span class="field-error">{{ $message }}</span>@enderror
                </div>
            </div>

            <div class="kk-field">
                <label for="email">Alamat email</label>
                <input id="email" name="email" value="{{ old('email') }}" type="email" placeholder="nama@domain.com" maxlength="254" required>
                @error('email')<span class="field-error">{{ $message }}</span>@enderror
            </div>

            <div class="kk-field-row">
                <div class="kk-field">
                    <label for="password">Kata sandi</label>
                    <input id="password" name="password" type="password" autocomplete="new-password" placeholder="Min. 12 karakter" minlength="12" required>
                </div>
                <div class="kk-field">
                    <label for="password_confirmation">Konfirmasi sandi</label>
                    <input id="password_confirmation" name="password_confirmation" type="password" autocomplete="new-password" placeholder="Ulangi kata sandi" minlength="12" required>
                </div>
            </div>
            @error('password')<span class="field-error">{{ $message }}</span>@enderror

            <footer class="kk-modal-foot">
                <button type="button" class="button" data-modal-close>Batal</button>
                <button type="submit" class="primary">Buat Akun Pilot</button>
            </footer>
        </form>
    </div>
</div>
@endsection
