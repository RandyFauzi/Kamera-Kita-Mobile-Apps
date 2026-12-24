@extends('trial.layout')
@section('title', 'Client Trial Dataset')
@section('content')
@php
    $hasFilter = !empty($filters['q']) || !empty($filters['imu']);
    $imuLabels = ['valid' => 'Valid', 'invalid' => 'Invalid', 'unchecked' => 'Unchecked'];
    $imuClasses = ['valid' => 'approved', 'invalid' => 'rejected', 'unchecked' => 'pending'];
@endphp

<div class="kk-dashboard">
    <section class="panel kk-trial-hero">
        <div>
            <span class="kk-stat-kicker" style="color:var(--blue)">CLIENT TRIAL DATASET</span>
            <h1>Egocentric Video &amp; IMU Sensor Samples</h1>
            <p class="muted">Direct, login-free access to QC-approved egocentric video recordings, synchronized 6-axis IMU telemetry, per-frame timestamps, and structured quality manifests from KameraKita.ai. Preview outputs and download evaluation packages below.</p>
        </div>
        <div class="kk-trial-stats">
            <div class="kk-trial-stat">
                <span class="kk-stat-kicker">QC-APPROVED SAMPLES</span>
                <strong>{{ number_format($stats['total']) }}</strong>
                <span class="muted">Ready for review &amp; download</span>
            </div>
            <div class="kk-trial-stat">
                <span class="kk-stat-kicker">VALIDATED IMU</span>
                <strong>{{ number_format($stats['imu_valid']) }}</strong>
                <span class="muted">Synchronized ACCEL &amp; GYRO</span>
            </div>
            <div class="kk-trial-stat">
                <span class="kk-stat-kicker">DELIVERY FORMAT</span>
                <strong>MP4 · CSV · JSON</strong>
                <span class="muted">Physical-AI Schema v3.3</span>
            </div>
        </div>
    </section>

    <section class="panel">
        <header class="section-heading">
            <div>
                <h2>Trial Sample Catalog</h2>
                <p class="muted">Showing {{ number_format($clips->count()) }} of {{ number_format($clips->total()) }} verified clips</p>
            </div>
        </header>

        <form method="get" action="{{ route('trial.index') }}" class="toolbar-row" style="border-bottom: 1px solid var(--line);">
            <div class="search-wrap">
                <svg class="search-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="11" cy="11" r="8"/><path d="M21 21l-4.35-4.35"/></svg>
                <input type="search" name="q" value="{{ $filters['q'] ?? '' }}" aria-label="Search task name or sample UUID" placeholder="Search by task name or sample UUID..." maxlength="120">
            </div>
            <select name="imu" aria-label="Filter by IMU status">
                <option value="">All IMU statuses</option>
                <option value="valid" @selected(($filters['imu'] ?? '') === 'valid')>IMU Valid</option>
                <option value="unchecked" @selected(($filters['imu'] ?? '') === 'unchecked')>Unchecked</option>
            </select>
            <div class="actions">
                <button class="primary" type="submit">Search</button>
                @if($hasFilter)<a class="button" href="{{ route('trial.index') }}">Reset</a>@endif
            </div>
        </form>

        @if($clips->isEmpty())
            <div class="kk-empty-state">
                <div class="kk-empty-icon" aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M15 10l4.553-2.276A1 1 0 0121 8.618v6.764a1 1 0 01-1.447.894L15 14M5 18h8a2 2 0 002-2V8a2 2 0 00-2-2H5a2 2 0 00-2 2v8a2 2 0 002 2z"/></svg>
                </div>
                <h3>No trial samples available</h3>
                <p class="muted">
                    @if($hasFilter)
                        No samples match your current search or filter criteria.
                    @else
                        Clips that pass quality control will automatically appear in this trial portal.
                    @endif
                </p>
                @if($hasFilter)
                    <a class="button" href="{{ route('trial.index') }}">Reset Filters</a>
                @endif
            </div>
        @else
            <div class="kk-table-wrap">
                <table class="data">
                    <thead>
                        <tr>
                            <th scope="col">Task &amp; Sample ID</th>
                            <th scope="col" class="nowrap">Track</th>
                            <th scope="col" class="nowrap">Captured (UTC+8)</th>
                            <th scope="col" class="nowrap">QC Status</th>
                            <th scope="col" class="nowrap">IMU Sensor</th>
                            <th scope="col" class="col-action nowrap">Actions</th>
                        </tr>
                    </thead>
                    <tbody>
                    @foreach($clips as $item)
                        @php
                            $imuKey = $item->imu_status ?? 'unchecked';
                        @endphp
                        <tr>
                            <th scope="row">
                                <a class="record-link" href="{{ route('trial.show', $item->uuid) }}">{{ $item->task_name }}</a>
                                <div class="row-meta">
                                    <span class="mono">{{ substr($item->uuid, 0, 8) }}</span> · Anonymized Contributor
                                </div>
                            </th>
                            <td class="nowrap">
                                <span class="mobile-label">Track</span>
                                <span class="badge">{{ $item->narrated ? 'Narrated' : 'Original' }}</span>
                            </td>
                            <td class="nowrap">
                                <span class="mobile-label">Captured</span>
                                <time datetime="{{ $item->received_at->toAtomString() }}">{{ $item->received_at->setTimezone('Asia/Makassar')->format('Y-m-d H:i') }}</time>
                            </td>
                            <td class="nowrap">
                                <span class="mobile-label">QC Status</span>
                                <span class="badge approved">Approved</span>
                            </td>
                            <td class="nowrap">
                                <span class="mobile-label">IMU Sensor</span>
                                <span class="badge {{ $imuClasses[$imuKey] ?? 'pending' }}">{{ $imuLabels[$imuKey] ?? 'Unchecked' }}</span>
                            </td>
                            <td class="col-action nowrap">
                                <div class="actions" style="justify-content:flex-end">
                                    <a class="button btn-sm nowrap" href="{{ route('trial.bundle', $item->uuid) }}">ZIP</a>
                                    <a class="button primary btn-sm nowrap" href="{{ route('trial.show', $item->uuid) }}">View Details &rarr;</a>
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
