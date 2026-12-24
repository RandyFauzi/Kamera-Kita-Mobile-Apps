@extends('admin.layout')
@section('title', 'Rekaman')
@section('content')
@php
    $hasAdvanced = !empty($filters['narrated']) || isset($filters['narrated'])
        || !empty($filters['contributor']) || !empty($filters['date_from'])
        || !empty($filters['date_to']) || !empty($filters['date'])
        || isset($filters['synthetic']) || (($filters['sort'] ?? 'latest') !== 'latest');
    $hasAnyFilter = $hasAdvanced || !empty($filters['q']) || !empty($filters['status']) || !empty($filters['imu']);
    $canBulkReview = auth('admin')->user()->can('reviewAny', App\Models\Clip::class);
    $canBulkDelete = auth('admin')->user()->can('deleteAny', App\Models\Clip::class);
@endphp

<div class="kk-dashboard">
    <header class="page-heading">
        <p class="muted">Pantau unggahan klip, validasi sensor IMU, dan kelola keputusan QC dalam satu tempat.</p>
        <div class="actions">
            <a class="button" href="{{ route('admin.clips.export', request()->query()) }}">
                <svg class="btn-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"/></svg>
                <span>Unduh Laporan CSV</span>
            </a>
            <a class="button ghost" href="{{ route('admin.clips.export', array_merge(request()->query(), ['format' => 'json'])) }}">
                <span>Export Manifest JSON</span>
            </a>
        </div>
    </header>

    {{-- Live-count Quick Filter Tabs --}}
    <div class="chip-bar" aria-label="Filter cepat">
        <a class="chip @if(!$hasAnyFilter) is-active @endif" href="{{ route('admin.clips') }}">
            Semua <span class="chip-count">{{ number_format($summaryCounts['all'], 0, ',', '.') }}</span>
        </a>
        <a class="chip @if(($filters['status'] ?? '') === 'pending') is-active @endif" href="{{ route('admin.clips', ['status' => 'pending']) }}">
            Menunggu QC <span class="chip-count">{{ number_format($summaryCounts['pending'], 0, ',', '.') }}</span>
        </a>
        <a class="chip @if(($filters['status'] ?? '') === 'approved') is-active @endif" href="{{ route('admin.clips', ['status' => 'approved']) }}">
            Disetujui <span class="chip-count">{{ number_format($summaryCounts['approved'], 0, ',', '.') }}</span>
        </a>
        <a class="chip @if(($filters['status'] ?? '') === 'revision_requested') is-active @endif" href="{{ route('admin.clips', ['status' => 'revision_requested']) }}">
            Perlu Revisi <span class="chip-count">{{ number_format($summaryCounts['revision_requested'], 0, ',', '.') }}</span>
        </a>
        <a class="chip @if(($filters['imu'] ?? '') === 'invalid') is-active @endif" href="{{ route('admin.clips', ['imu' => 'invalid']) }}">
            IMU Bermasalah <span class="chip-count">{{ number_format($summaryCounts['imu_invalid'], 0, ',', '.') }}</span>
        </a>
        <a class="chip @if(($filters['narrated'] ?? '') === '1') is-active @endif" href="{{ route('admin.clips', ['narrated' => '1']) }}">
            Bernarasi <span class="chip-count">{{ number_format($summaryCounts['narrated'], 0, ',', '.') }}</span>
        </a>
    </div>

    {{-- Modern Toolbar + Collapsible Advanced Filters --}}
    <section class="panel" aria-label="Filter rekaman">
        <form method="get" action="{{ route('admin.clips') }}">
            <div class="toolbar-row">
                <div class="search-wrap">
                    <svg class="search-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="11" cy="11" r="8"/><path d="M21 21l-4.35-4.35"/></svg>
                    <input type="search" name="q" value="{{ $filters['q'] ?? '' }}" aria-label="Cari tugas, kontributor, atau UUID" placeholder="Cari tugas, kontributor, email, atau UUID..." maxlength="120">
                </div>
                <select name="status" aria-label="Filter Status QC">
                    <option value="">Semua status QC</option>
                    @foreach(App\Models\QcReview::LABELS as $value => $label)
                        <option value="{{ $value }}" @selected(($filters['status'] ?? '') === $value)>{{ $label }}</option>
                    @endforeach
                </select>
                <select name="imu" aria-label="Filter Status IMU">
                    <option value="">Semua IMU CSV</option>
                    @foreach(App\Services\ImuCsv::LABELS as $value => $label)
                        <option value="{{ $value }}" @selected(($filters['imu'] ?? '') === $value)>{{ $label }}</option>
                    @endforeach
                </select>
                <div class="actions">
                    <button class="primary" type="submit">Terapkan</button>
                    @if($hasAnyFilter)
                        <a class="button" href="{{ route('admin.clips') }}">Reset</a>
                    @endif
                </div>
            </div>

            <details class="advanced-filters" @if($hasAdvanced) open @endif>
                <summary>
                    <span>Filter lanjutan</span>
                    @if($hasAdvanced)<span class="badge pending">Aktif</span>@endif
                </summary>
                <div class="filters-advanced-grid">
                    <label>Narasi
                        <select name="narrated">
                            <option value="">Semua versi</option>
                            <option value="1" @selected(($filters['narrated'] ?? '') === '1')>Bernarasi</option>
                            <option value="0" @selected(($filters['narrated'] ?? '') === '0')>Tanpa narasi</option>
                        </select>
                    </label>
                    <label>Kontributor
                        <select name="contributor">
                            <option value="">Semua kontributor</option>
                            @foreach($contributors as $person)
                                <option value="{{ $person->id }}" @selected((string) ($filters['contributor'] ?? '') === (string) $person->id)>{{ $person->name }}</option>
                            @endforeach
                        </select>
                    </label>
                    <label>Dari tanggal
                        <input type="date" name="date_from" value="{{ $filters['date_from'] ?? ($filters['date'] ?? '') }}">
                    </label>
                    <label>Sampai tanggal
                        <input type="date" name="date_to" value="{{ $filters['date_to'] ?? ($filters['date'] ?? '') }}">
                    </label>
                    <label>Jenis data
                        <select name="synthetic">
                            <option value="">Semua data</option>
                            <option value="0" @selected(($filters['synthetic'] ?? '') === '0')>Produksi saja</option>
                            <option value="1" @selected(($filters['synthetic'] ?? '') === '1')>Data tes saja</option>
                        </select>
                    </label>
                    <label>Urutkan
                        <select name="sort">
                            <option value="latest" @selected(($filters['sort'] ?? 'latest') === 'latest')>Terbaru masuk</option>
                            <option value="oldest" @selected(($filters['sort'] ?? '') === 'oldest')>Terlama masuk</option>
                            <option value="task" @selected(($filters['sort'] ?? '') === 'task')>Nama tugas (A–Z)</option>
                        </select>
                    </label>
                </div>
            </details>
        </form>
    </section>

    {{-- Bulk QC Bar + Table --}}
    <section class="panel">
        <header class="section-heading">
            <div>
                <h2>Hasil Rekaman</h2>
                <p class="muted">Menampilkan {{ number_format($clips->count(), 0, ',', '.') }} dari {{ number_format($clips->total(), 0, ',', '.') }} klip</p>
            </div>
            @if($canBulkReview && $clips->isNotEmpty())
            <form id="bulk-qc-form" class="bulk-bar" method="post" action="{{ route('admin.clips.bulk-review') }}">
                @csrf
                <select name="decision" aria-label="Keputusan QC massal" required>
                    <option value="">Aksi QC massal...</option>
                    <option value="approved">Setujui terpilih</option>
                    <option value="revision_requested">Minta revisi</option>
                    <option value="rejected">Tolak terpilih</option>
                </select>
                <input type="text" name="reason" placeholder="Catatan (wajib jika revisi/tolak)" maxlength="2000" aria-label="Catatan QC massal">
                <button type="submit" class="button primary">Terapkan QC</button>
                @if($canBulkDelete)
                <button type="submit" class="button danger" formaction="{{ route('admin.clips.bulk-delete') }}" formnovalidate onclick="return confirm('Hapus permanen semua rekaman terpilih dari Cloudflare R2, penyimpanan lokal, dan database? Tindakan ini tidak dapat dibatalkan.');">Hapus Terpilih</button>
                @endif
            </form>
            @endif
        </header>

        @if($clips->isEmpty())
            <div class="kk-empty-state">
                <div class="kk-empty-icon" aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M15 10l4.553-2.276A1 1 0 0121 8.618v6.764a1 1 0 01-1.447.894L15 14M5 18h8a2 2 0 002-2V8a2 2 0 00-2-2H5a2 2 0 00-2 2v8a2 2 0 002 2z"/></svg>
                </div>
                <h3>Tidak ada rekaman ditemukan</h3>
                <p class="muted">
                    @if($hasAnyFilter)
                        Tidak ada klip yang cocok dengan kombinasi filter saat ini.
                    @else
                        Rekaman yang diunggah dari aplikasi KameraKita Mobile akan muncul di sini.
                    @endif
                </p>
                @if($hasAnyFilter)
                    <a class="button" href="{{ route('admin.clips') }}">Reset Filter</a>
                @endif
            </div>
        @else
            @include('admin.partials.clip-table', ['empty' => 'Tidak ada rekaman untuk filter ini.', 'selectable' => $canBulkReview])
            {{ $clips->links('admin.partials.pagination') }}
        @endif
    </section>
</div>
@endsection
