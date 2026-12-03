@extends('admin.layout')
@section('title', 'Daftar Task')
@section('content')
@php
    $hasFilter = !empty($filters['q']) || !empty($filters['category']) || !empty($filters['status']);
    $openCreateModal = $errors->hasAny(['domain', 'task_name', 'category', 'description', 'estimated_minutes', 'max_duration_minutes', 'steps_text', 'donts_text']);
@endphp

<div class="kk-dashboard">
    <header class="page-heading">
        <div class="actions">
            @if($selectedDomain)
                <a class="button btn-sm" href="{{ route('admin.tasks') }}">
                    <svg class="btn-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M19 12H5M12 19l-7-7 7-7"/></svg>
                    <span>Semua Grup</span>
                </a>
                <span class="muted">/</span>
                <strong>{{ $domains[$selectedDomain] }}</strong>
            @else
                <p class="muted">Pilih grup utama (<strong>Household</strong> atau <strong>Industrial</strong>) untuk melihat dan mengelola katalog task Mobile.</p>
            @endif
        </div>
        <div class="actions">
            <button type="button" class="primary" data-modal-open="modal-create-task">
                <svg class="btn-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 5v14M5 12h14"/></svg>
                <span>Buat Task Baru</span>
            </button>
        </div>
    </header>

    @if($selectedDomain === null)
        {{-- Step 1: Two Category Selector Cards (Household & Industrial) --}}
        <div class="kk-domain-grid">
            <a class="panel kk-domain-card" href="{{ route('admin.tasks', ['domain' => 'household']) }}">
                <div class="kk-domain-top">
                    <span class="kk-domain-icon is-sky" aria-hidden="true">
                        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0h6"/></svg>
                    </span>
                    <span class="badge">{{ number_format($domainStats['household']['active'], 0, ',', '.') }} aktif</span>
                </div>
                <h2>Household</h2>
                <p class="muted">Tugas rumah tangga, aktivitas harian, perawatan rumah, memasak, dan kerajinan domestik.</p>
                <div class="kk-domain-foot">
                    <span>{{ number_format($domainStats['household']['total'], 0, ',', '.') }} total task</span>
                    <span class="kk-domain-cta">Buka Katalog →</span>
                </div>
            </a>

            <a class="panel kk-domain-card" href="{{ route('admin.tasks', ['domain' => 'industrial']) }}">
                <div class="kk-domain-top">
                    <span class="kk-domain-icon is-blue" aria-hidden="true">
                        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M14.7 6.3a1 1 0 000 1.4l1.6 1.6a1 1 0 001.4 0l3.77-3.77a6 6 0 01-7.94 7.94l-6.91 6.91a2.12 2.12 0 01-3-3l6.91-6.91a6 6 0 017.94-7.94l-3.76 3.76z"/></svg>
                    </span>
                    <span class="badge approved">{{ number_format($domainStats['industrial']['active'], 0, ',', '.') }} aktif</span>
                </div>
                <h2>Industrial</h2>
                <p class="muted">Pekerjaan bengkel, pertukangan kayu, perbaikan teknis, elektronik, dan keahlian terampil.</p>
                <div class="kk-domain-foot">
                    <span>{{ number_format($domainStats['industrial']['total'], 0, ',', '.') }} total task</span>
                    <span class="kk-domain-cta">Buka Katalog →</span>
                </div>
            </a>
        </div>
    @else
        {{-- Step 2: Filtered Task Catalog for Selected Domain --}}
        <div class="kk-stats-grid">
            <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.tasks', ['domain' => $selectedDomain]) }}">
                <div>
                    <span class="kk-stat-kicker">TOTAL {{ strtoupper($domains[$selectedDomain]) }}</span>
                    <strong>{{ number_format($stats['total'], 0, ',', '.') }}</strong>
                    <span class="muted">Di katalog</span>
                </div>
                <span class="kk-stat-icon is-blue" aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2"/></svg>
                </span>
            </a>
            <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.tasks', ['domain' => $selectedDomain, 'status' => 'active']) }}">
                <div>
                    <span class="kk-stat-kicker">TASK AKTIF</span>
                    <strong>{{ number_format($stats['active'], 0, ',', '.') }}</strong>
                    <span class="badge approved">Tampil di Mobile</span>
                </div>
                <span class="kk-stat-icon is-green" aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 6L9 17l-5-5"/></svg>
                </span>
            </a>
            <a class="panel kk-stat-tile" style="text-decoration:none" href="{{ route('admin.tasks', ['domain' => $selectedDomain, 'status' => 'inactive']) }}">
                <div>
                    <span class="kk-stat-kicker">NONAKTIF</span>
                    <strong>{{ number_format($stats['inactive'], 0, ',', '.') }}</strong>
                    <span class="muted">Disembunyikan</span>
                </div>
                <span class="kk-stat-icon is-purple" aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="9"/><path d="M10 9v6M14 9v6"/></svg>
                </span>
            </a>
            <div class="panel kk-stat-tile">
                <div>
                    <span class="kk-stat-kicker">KATEGORI AKTIF</span>
                    <strong>{{ number_format($stats['categories'], 0, ',', '.') }}</strong>
                    <span class="muted">Bidang keahlian</span>
                </div>
                <span class="kk-stat-icon is-indigo" aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M20.59 13.41l-7.17 7.17a2 2 0 01-2.83 0L2 12V2h10l8.59 8.59a2 2 0 010 2.82z"/><circle cx="7" cy="7" r="1.5"/></svg>
                </span>
            </div>
        </div>

        <section class="panel">
            <header class="section-heading">
                <div>
                    <h2>Katalog {{ $domains[$selectedDomain] }}</h2>
                    <p class="muted">{{ number_format($tasks->total(), 0, ',', '.') }} task tersedia · Sinkron otomatis dengan aplikasi Mobile</p>
                </div>
            </header>

            <form method="get" action="{{ route('admin.tasks') }}" class="toolbar-row" style="border-bottom: 1px solid var(--line);">
                <input type="hidden" name="domain" value="{{ $selectedDomain }}">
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
                    @if($hasFilter)<a class="button" href="{{ route('admin.tasks', ['domain' => $selectedDomain]) }}">Reset</a>@endif
                </div>
            </form>

            @if($tasks->isEmpty())
                <div class="kk-empty-state">
                    <div class="kk-empty-icon" aria-hidden="true">
                        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2"/></svg>
                    </div>
                    <h3>Belum ada task di {{ $domains[$selectedDomain] }}</h3>
                    <p class="muted">
                        @if($hasFilter)
                            Tidak ada task yang sesuai dengan filter pencarian Anda.
                        @else
                            Tambahkan task pertama untuk grup {{ $domains[$selectedDomain] }} agar langsung tampil di aplikasi KameraKita Mobile.
                        @endif
                    </p>
                    @if($hasFilter)
                        <a class="button" href="{{ route('admin.tasks', ['domain' => $selectedDomain]) }}">Reset Filter</a>
                    @else
                        <button type="button" class="primary" data-modal-open="modal-create-task">+ Buat Task {{ $domains[$selectedDomain] }}</button>
                    @endif
                </div>
            @else
                <div class="kk-table-wrap">
                    <table class="data">
                        <thead>
                            <tr>
                                <th scope="col">Task &amp; Deskripsi</th>
                                <th scope="col" class="nowrap">Kategori</th>
                                <th scope="col" class="nowrap">Durasi</th>
                                <th scope="col" class="nowrap">SOP</th>
                                <th scope="col" class="nowrap">Status</th>
                                <th scope="col" class="col-action nowrap">Aksi</th>
                            </tr>
                        </thead>
                        <tbody>
                        @foreach($tasks as $item)
                            <tr>
                                <th scope="row">
                                    <a class="record-link" href="{{ route('admin.tasks.edit', $item) }}">{{ $item->task_name }}</a>
                                    @if($item->description)<div class="row-meta">{{ Str::limit($item->description, 100) }}</div>@endif
                                </th>
                                <td class="nowrap">
                                    <span class="mobile-label">Kategori</span>
                                    <span class="badge">{{ $item->category }}</span>
                                </td>
                                <td class="nowrap">
                                    <span class="mobile-label">Durasi</span>
                                    {{ $item->estimated_minutes }}–{{ $item->max_duration_minutes }} mnt
                                </td>
                                <td class="nowrap">
                                    <span class="mobile-label">SOP</span>
                                    <span class="badge">{{ count($item->steps ?? []) }} langkah · {{ count($item->donts ?? []) }} larangan</span>
                                </td>
                                <td class="nowrap">
                                    <span class="mobile-label">Status</span>
                                    <span class="badge {{ $item->active ? 'approved' : 'rejected' }}">{{ $item->active ? 'Aktif' : 'Nonaktif' }}</span>
                                </td>
                                <td class="col-action nowrap">
                                    <div class="actions" style="justify-content:flex-end; flex-wrap:nowrap;">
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
                </div>
            @endif
            {{ $tasks->links('admin.partials.pagination') }}
        </section>
    @endif
</div>

{{-- Modern Modal: Buat Task Baru --}}
<div id="modal-create-task" class="kk-modal-backdrop @if($openCreateModal) is-open @endif" role="dialog" aria-modal="true" aria-labelledby="modal-task-title" @if(!$openCreateModal) hidden @endif>
    <div class="kk-modal kk-modal-wide">
        <header class="kk-modal-head">
            <div class="kk-modal-title-wrap">
                <span class="kk-stat-icon is-blue" aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2"/></svg>
                </span>
                <div>
                    <h2 id="modal-task-title">Buat Task Baru</h2>
                    <p class="muted">Task aktif langsung tersinkron ke katalog aplikasi KameraKita Mobile.</p>
                </div>
            </div>
            <button type="button" class="kk-modal-close" data-modal-close aria-label="Tutup">&times;</button>
        </header>
        @include('admin.partials.task-form')
    </div>
</div>
@endsection
