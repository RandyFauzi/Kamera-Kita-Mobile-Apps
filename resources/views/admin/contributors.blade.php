@extends('admin.layout')
@section('title', 'Kontributor')
@section('content')
@php $hasFilter = !empty($filters['q']) || !empty($filters['status']); @endphp

<div class="kk-dashboard">
    <header class="page-heading">
        <p class="muted">Kelola akses akun kontributor, status aktif, dan pembuatan akun pilot aplikasi Mobile.</p>
    </header>

    {{-- Summary Stat Cards --}}
    <div class="kk-stats-grid">
        <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.contributors') }}">
            <div>
                <span class="kk-stat-kicker">TOTAL AKUN</span>
                <strong>{{ number_format($stats['total'], 0, ',', '.') }}</strong>
                <span class="muted">Terdaftar</span>
            </div>
            <span class="kk-stat-icon is-blue" aria-hidden="true">👥</span>
        </a>
        <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.contributors', ['status' => 'active']) }}">
            <div>
                <span class="kk-stat-kicker">AKUN AKTIF</span>
                <strong>{{ number_format($stats['active'], 0, ',', '.') }}</strong>
                <span class="badge approved">Dapat unggah</span>
            </div>
            <span class="kk-stat-icon is-green" aria-hidden="true">✓</span>
        </a>
        <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.contributors', ['status' => 'suspended']) }}">
            <div>
                <span class="kk-stat-kicker">DITANGGUHKAN</span>
                <strong>{{ number_format($stats['suspended'], 0, ',', '.') }}</strong>
                <span class="badge rejected">Token dicabut</span>
            </div>
            <span class="kk-stat-icon is-purple" aria-hidden="true">⏸</span>
        </a>
        <div class="panel kk-stat-tile">
            <div>
                <span class="kk-stat-kicker">KEBIJAKAN SANDI</span>
                <strong>Min. 12</strong>
                <span class="muted">Karakter wajib</span>
            </div>
            <span class="kk-stat-icon is-indigo" aria-hidden="true">🔒</span>
        </div>
    </div>

    <div class="account-grid">
        <section class="panel">
            <header class="section-heading">
                <div>
                    <h2>Daftar Akun Kontributor</h2>
                    <p class="muted">{{ number_format($contributors->total(), 0, ',', '.') }} akun ditemukan</p>
                </div>
            </header>

            <form method="get" action="{{ route('admin.contributors') }}" class="toolbar-row" style="border-bottom: 1px solid var(--line);">
                <div class="search-wrap" style="grid-column: span 2;">
                    <svg class="search-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="11" cy="11" r="8"/><path d="M21 21l-4.35-4.35"/></svg>
                    <input type="search" name="q" value="{{ $filters['q'] ?? '' }}" aria-label="Cari nama atau email" placeholder="Cari nama atau email kontributor..." maxlength="120">
                </div>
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
                            Buat akun pilot baru melalui formulir di sebelah kanan agar kontributor dapat masuk di aplikasi Mobile.
                        @endif
                    </p>
                    @if($hasFilter)<a class="button" href="{{ route('admin.contributors') }}">Reset Filter</a>@endif
                </div>
            @else
                <table class="data">
                    <thead>
                        <tr>
                            <th scope="col">Kontributor</th>
                            <th scope="col">Klip</th>
                            <th scope="col">Status</th>
                            <th scope="col" class="col-action">Tindakan</th>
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
                            <td><span class="mobile-label">Klip</span><span class="badge">{{ $person->clips_count }} klip</span></td>
                            <td><span class="mobile-label">Status</span><span class="badge {{ $person->active ? 'approved' : 'rejected' }}">{{ $person->active ? 'Aktif' : 'Ditangguhkan' }}</span></td>
                            <td class="col-action">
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
            @endif
            {{ $contributors->links('admin.partials.pagination') }}
        </section>

        <section id="buat-akun" class="panel padded">
            <header class="kk-card-head" style="margin-bottom: .5rem;">
                <div>
                    <h2>Buat Akun Pilot</h2>
                    <p class="muted">Akun langsung aktif untuk login di aplikasi Mobile.</p>
                </div>
            </header>
            <form method="post" class="stack" action="{{ route('admin.contributors.store') }}">
                @csrf
                <label for="name">Nama lengkap</label>
                <input id="name" name="name" value="{{ old('name') }}" placeholder="Contoh: Budi Santoso" maxlength="120" required>
                @error('name')<span class="field-error">{{ $message }}</span>@enderror

                <label for="email">Alamat email</label>
                <input id="email" name="email" value="{{ old('email') }}" type="email" placeholder="nama@domain.com" maxlength="254" required>
                @error('email')<span class="field-error">{{ $message }}</span>@enderror

                <label for="password">Kata sandi (min. 12 karakter)</label>
                <input id="password" name="password" type="password" autocomplete="new-password" minlength="12" required>
                @error('password')<span class="field-error">{{ $message }}</span>@enderror

                <label for="password_confirmation">Konfirmasi kata sandi</label>
                <input id="password_confirmation" name="password_confirmation" type="password" autocomplete="new-password" minlength="12" required>

                <button class="primary" type="submit">Buat Akun Pilot</button>
            </form>
        </section>
    </div>
</div>
@endsection
