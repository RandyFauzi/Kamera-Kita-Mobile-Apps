@extends('trial.layout')
@section('title', 'Data Trial Klien')
@section('content')
@php
    $hasFilter = !empty($filters['q']) || !empty($filters['imu']);
@endphp

<div class="kk-dashboard">
    <section class="panel kk-trial-hero">
        <div>
            <span class="kk-stat-kicker" style="color:var(--blue)">CLIENT TRIAL DATASET</span>
            <h1>Sampel Data Egocentric &amp; Sensor IMU</h1>
            <p class="muted">Akses langsung ke rekaman video, telemetri sensor IMU 6-axis, frame timestamps, dan manifest kualitas yang telah lulus verifikasi QC KameraKita.ai. Anda dapat meninjau detail output dan mengunduh paket sampel tanpa login.</p>
        </div>
        <div class="kk-trial-stats">
            <div class="kk-trial-stat">
                <span class="kk-stat-kicker">SAMPEL LULUS QC</span>
                <strong>{{ number_format($stats['total'], 0, ',', '.') }}</strong>
                <span class="muted">Siap ditinjau &amp; diunduh</span>
            </div>
            <div class="kk-trial-stat">
                <span class="kk-stat-kicker">IMU TERVALIDASI</span>
                <strong>{{ number_format($stats['imu_valid'], 0, ',', '.') }}</strong>
                <span class="muted">ACCEL + GYRO sinkron</span>
            </div>
            <div class="kk-trial-stat">
                <span class="kk-stat-kicker">FORMAT OUTPUT</span>
                <strong>MP4 · CSV · JSON</strong>
                <span class="muted">Physical-AI Schema v3.3</span>
            </div>
        </div>
    </section>

    <section class="panel">
        <header class="section-heading">
            <div>
                <h2>Daftar Sampel Trial</h2>
                <p class="muted">Menampilkan {{ number_format($clips->count(), 0, ',', '.') }} dari {{ number_format($clips->total(), 0, ',', '.') }} klip terverifikasi</p>
            </div>
        </header>

        <form method="get" action="{{ route('trial.index') }}" class="toolbar-row" style="border-bottom: 1px solid var(--line);">
            <div class="search-wrap">
                <svg class="search-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="11" cy="11" r="8"/><path d="M21 21l-4.35-4.35"/></svg>
                <input type="search" name="q" value="{{ $filters['q'] ?? '' }}" aria-label="Cari nama tugas atau ID sampel" placeholder="Cari nama tugas atau UUID sampel..." maxlength="120">
            </div>
            <select name="imu" aria-label="Filter status IMU">
                <option value="">Semua status IMU</option>
                <option value="valid" @selected(($filters['imu'] ?? '') === 'valid')>IMU Valid</option>
                <option value="unchecked" @selected(($filters['imu'] ?? '') === 'unchecked')>Belum dicek</option>
            </select>
            <div class="actions">
                <button class="primary" type="submit">Cari</button>
                @if($hasFilter)<a class="button" href="{{ route('trial.index') }}">Reset</a>@endif
            </div>
        </form>

        @if($clips->isEmpty())
            <div class="kk-empty-state">
                <div class="kk-empty-icon" aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M15 10l4.553-2.276A1 1 0 0121 8.618v6.764a1 1 0 01-1.447.894L15 14M5 18h8a2 2 0 002-2V8a2 2 0 00-2-2H5a2 2 0 00-2 2v8a2 2 0 002 2z"/></svg>
                </div>
                <h3>Belum ada sampel trial yang tersedia</h3>
                <p class="muted">
                    @if($hasFilter)
                        Tidak ada sampel yang cocok dengan filter pencarian Anda.
                    @else
                        Klip yang berstatus Lulus QC akan otomatis tampil di portal trial ini.
                    @endif
                </p>
                @if($hasFilter)
                    <a class="button" href="{{ route('trial.index') }}">Reset Filter</a>
                @endif
            </div>
        @else
            <div class="kk-table-wrap">
                <table class="data">
                    <thead>
                        <tr>
                            <th scope="col">Tugas &amp; ID Sampel</th>
                            <th scope="col" class="nowrap">Versi</th>
                            <th scope="col" class="nowrap">Tanggal (WITA)</th>
                            <th scope="col" class="nowrap">Status QC</th>
                            <th scope="col" class="nowrap">Sensor IMU</th>
                            <th scope="col" class="col-action nowrap">Aksi</th>
                        </tr>
                    </thead>
                    <tbody>
                    @foreach($clips as $item)
                        <tr>
                            <th scope="row">
                                <a class="record-link" href="{{ route('trial.show', $item->uuid) }}">{{ $item->task_name }}</a>
                                <div class="row-meta">
                                    <span class="mono">{{ substr($item->uuid, 0, 8) }}</span> · Anonymized Contributor
                                </div>
                            </th>
                            <td class="nowrap">
                                <span class="mobile-label">Versi</span>
                                <span class="badge">{{ $item->narrated ? 'Bernarasi' : 'Asli' }}</span>
                            </td>
                            <td class="nowrap">
                                <span class="mobile-label">Tanggal (WITA)</span>
                                <time datetime="{{ $item->received_at->toAtomString() }}">{{ $item->received_at->setTimezone('Asia/Makassar')->format('d/m/Y H:i') }}</time>
                            </td>
                            <td class="nowrap">
                                <span class="mobile-label">Status QC</span>
                                <span class="badge approved">Lulus QC</span>
                            </td>
                            <td class="nowrap">
                                <span class="mobile-label">Sensor IMU</span>
                                @include('admin.partials.imu', ['imuStatus' => $item->imu_status])
                            </td>
                            <td class="col-action nowrap">
                                <div class="actions" style="justify-content:flex-end">
                                    <a class="button btn-sm nowrap" href="{{ route('trial.bundle', $item->uuid) }}">ZIP</a>
                                    <a class="button primary btn-sm nowrap" href="{{ route('trial.show', $item->uuid) }}">Lihat Detail &rarr;</a>
                                </div>
                            </td>
                        </tr>
                    @endforeach
                    </tbody>
                </table>
            </div>
        @endif
        {{ $clips->links('admin.partials.pagination') }}
    </section>
</div>
@endsection
