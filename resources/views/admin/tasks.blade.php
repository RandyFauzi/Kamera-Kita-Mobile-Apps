@extends('admin.layout')
@section('title', 'Daftar Task')
@section('content')
@php $hasFilter = !empty($filters['q']) || !empty($filters['category']) || !empty($filters['status']); @endphp

<div class="kk-dashboard">
    <header class="page-heading">
        <p class="muted">Kelola katalog tugas, durasi, deskripsi, dan panduan SOP yang tampil di aplikasi KameraKita Mobile.</p>
    </header>

    <div class="kk-stats-grid">
        <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.tasks') }}">
            <div>
                <span class="kk-stat-kicker">TOTAL TASK</span>
                <strong>{{ number_format($stats['total'], 0, ',', '.') }}</strong>
                <span class="muted">Di katalog</span>
            </div>
            <span class="kk-stat-icon is-blue" aria-hidden="true">📋</span>
        </a>
        <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.tasks', ['status' => 'active']) }}">
            <div>
                <span class="kk-stat-kicker">TASK AKTIF</span>
                <strong>{{ number_format($stats['active'], 0, ',', '.') }}</strong>
                <span class="badge approved">Tampil di Mobile</span>
            </div>
            <span class="kk-stat-icon is-green" aria-hidden="true">✓</span>
        </a>
        <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.tasks', ['status' => 'inactive']) }}">
            <div>
                <span class="kk-stat-kicker">NONAKTIF</span>
                <strong>{{ number_format($stats['inactive'], 0, ',', '.') }}</strong>
                <span class="muted">Disembunyikan</span>
            </div>
            <span class="kk-stat-icon is-purple" aria-hidden="true">⏸</span>
        </a>
        <div class="panel kk-stat-tile">
            <div>
                <span class="kk-stat-kicker">KATEGORI AKTIF</span>
                <strong>{{ number_format($stats['categories'], 0, ',', '.') }}</strong>
                <span class="muted">Bidang keahlian</span>
            </div>
            <span class="kk-stat-icon is-indigo" aria-hidden="true">🏷</span>
        </div>
    </div>

    <div class="account-grid">
        <section class="panel">
            <header class="section-heading">
                <div>
                    <h2>Katalog Task Mobile</h2>
                    <p class="muted">{{ number_format($tasks->total(), 0, ',', '.') }} task tersedia</p>
                </div>
            </header>

            <form method="get" action="{{ route('admin.tasks') }}" class="toolbar-row" style="border-bottom: 1px solid var(--line);">
                <div class="search-wrap">
                    <svg class="search-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="11" cy="11" r="8"/><path d="M21 21l-4.35-4.35"/></svg>
                    <input type="search" name="q" value="{{ $filters['q'] ?? '' }}" aria-label="Cari task" placeholder="Cari judul atau deskripsi task..." maxlength="120">
                </div>
                <select name="category" aria-label="Filter kategori">
                    <option value="">Semua kategori</option>
                    @foreach($categories as $cat)
                        <option value="{{ $cat }}" @selected(($filters['category'] ?? '') === $cat)>{{ $cat }}</option>
                    @endforeach
                </select>
                <select name="status" aria-label="Filter status">
                    <option value="">Semua status</option>
                    <option value="active" @selected(($filters['status'] ?? '') === 'active')>Aktif</option>
                    <option value="inactive" @selected(($filters['status'] ?? '') === 'inactive')>Nonaktif</option>
                </select>
                <div class="actions">
                    <button class="primary" type="submit">Cari</button>
                    @if($hasFilter)<a class="button" href="{{ route('admin.tasks') }}">Reset</a>@endif
                </div>
            </form>

            @if($tasks->isEmpty())
                <div class="kk-empty-state">
                    <h3>Belum ada task</h3>
                    <p class="muted">Tambahkan task baru melalui formulir di sebelah kanan agar langsung muncul di aplikasi Mobile.</p>
                </div>
            @else
                <table class="data">
                    <thead>
                        <tr>
                            <th scope="col">Task &amp; Deskripsi</th>
                            <th scope="col">Durasi</th>
                            <th scope="col">SOP</th>
                            <th scope="col">Status</th>
                            <th scope="col" class="col-action">Aksi</th>
                        </tr>
                    </thead>
                    <tbody>
                    @foreach($tasks as $item)
                        <tr>
                            <th scope="row">
                                <a class="record-link" href="{{ route('admin.tasks.edit', $item) }}">{{ $item->task_name }}</a>
                                <div class="row-meta">{{ $item->category }}</div>
                                @if($item->description)<div class="row-meta">{{ Str::limit($item->description, 90) }}</div>@endif
                            </th>
                            <td>
                                <span class="mobile-label">Durasi</span>
                                {{ $item->estimated_minutes }}–{{ $item->max_duration_minutes }} mnt
                            </td>
                            <td>
                                <span class="mobile-label">SOP</span>
                                <span class="badge">{{ count($item->steps ?? []) }} langkah · {{ count($item->donts ?? []) }} larangan</span>
                            </td>
                            <td>
                                <span class="mobile-label">Status</span>
                                <span class="badge {{ $item->active ? 'approved' : 'rejected' }}">{{ $item->active ? 'Aktif' : 'Nonaktif' }}</span>
                            </td>
                            <td class="col-action">
                                <div class="actions" style="justify-content:flex-end;">
                                    <a class="button btn-sm" href="{{ route('admin.tasks.edit', $item) }}">Edit</a>
                                    <form method="post" action="{{ route('admin.tasks.toggle', $item) }}">
                                        @csrf
                                        @method('PATCH')
                                        <button type="submit" class="btn-sm">{{ $item->active ? 'Nonaktifkan' : 'Aktifkan' }}</button>
                                    </form>
                                </div>
                            </td>
                        </tr>
                    @endforeach
                    </tbody>
                </table>
            @endif
            {{ $tasks->links('admin.partials.pagination') }}
        </section>

        <section class="panel padded">
            <header class="kk-card-head" style="margin-bottom: .5rem;">
                <div>
                    <h2>Buat Task Baru</h2>
                    <p class="muted">Task aktif langsung tersinkron ke API Mobile.</p>
                </div>
            </header>
            @include('admin.partials.task-form')
        </section>
    </div>
</div>
@endsection
