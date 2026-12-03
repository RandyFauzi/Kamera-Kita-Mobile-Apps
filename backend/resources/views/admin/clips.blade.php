@extends('admin.layout')
@section('title', 'Rekaman')
@section('content')
<header class="page-heading">
    <div>
        <h1>Rekaman</h1>
        <p>Temukan klip berdasarkan tugas, kontributor, validasi IMU, rentang tanggal, dan status revisi aktif.</p>
    </div>
    <div class="actions">
        <a class="button" href="{{ route('admin.clips.export', request()->query()) }}">Unduh Laporan CSV</a>
    </div>
</header>

<div class="chip-bar" aria-label="Filter cepat">
    <a class="chip @if(empty($filters['status']) && empty($filters['imu']) && !isset($filters['narrated'])) is-active @endif" href="{{ route('admin.clips') }}">Semua</a>
    <a class="chip @if(($filters['status'] ?? '') === 'pending') is-active @endif" href="{{ route('admin.clips', ['status' => 'pending']) }}">Menunggu QC</a>
    <a class="chip @if(($filters['status'] ?? '') === 'approved') is-active @endif" href="{{ route('admin.clips', ['status' => 'approved']) }}">Disetujui</a>
    <a class="chip @if(($filters['imu'] ?? '') === 'invalid') is-active @endif" href="{{ route('admin.clips', ['imu' => 'invalid']) }}">IMU Bermasalah</a>
    <a class="chip @if(($filters['narrated'] ?? '') === '1') is-active @endif" href="{{ route('admin.clips', ['narrated' => '1']) }}">Bernarasi</a>
</div>

<section class="panel" aria-label="Filter rekaman">
    <form class="filters-modern" method="get" action="{{ route('admin.clips') }}">
        <label class="filter-wide">Tugas, kontributor, atau UUID
            <input type="search" name="q" value="{{ $filters['q'] ?? '' }}" placeholder="Cari nama tugas, kontributor, email, atau UUID..." maxlength="120">
        </label>
        <label>Status QC
            <select name="status">
                <option value="">Semua status</option>
                @foreach(App\Models\QcReview::LABELS as $value => $label)
                    <option value="{{ $value }}" @selected(($filters['status'] ?? '') === $value)>{{ $label }}</option>
                @endforeach
            </select>
        </label>
        <label>Status IMU CSV
            <select name="imu">
                <option value="">Semua IMU</option>
                @foreach(App\Services\ImuCsv::LABELS as $value => $label)
                    <option value="{{ $value }}" @selected(($filters['imu'] ?? '') === $value)>{{ $label }}</option>
                @endforeach
            </select>
        </label>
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
        <div class="actions filter-actions">
            <button class="primary" type="submit">Terapkan</button>
            <a class="button" href="{{ route('admin.clips') }}">Reset</a>
        </div>
    </form>
</section>

<section class="panel">
    <header class="section-heading">
        <h2>Daftar rekaman</h2>
        <span class="badge">{{ number_format($clips->total(), 0, ',', '.') }} klip</span>
    </header>
    @include('admin.partials.clip-table', ['empty' => 'Tidak ada rekaman untuk filter ini.'])
    {{ $clips->links('admin.partials.pagination') }}
</section>
@endsection
