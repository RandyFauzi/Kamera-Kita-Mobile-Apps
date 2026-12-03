@extends('admin.layout')
@section('title', 'Dashboard Admin')
@section('content')
@php
    $admin = auth('admin')->user();
    $initial = strtoupper(substr($admin->email, 0, 1));
    $todayLabel = \Carbon\CarbonImmutable::now('Asia/Makassar')->locale('id')->translatedFormat('l, d F Y');
    $approved = (int) ($counts['approved'] ?? 0);
    $pending = (int) ($counts['pending'] ?? 0);
    $revision = (int) ($counts['revision_requested'] ?? 0);
    $rejected = (int) ($counts['rejected'] ?? 0);
    $imuValid = (int) ($imuCounts['valid'] ?? 0);
    $pct = fn (int $part): int => $totalClips > 0 ? (int) round(($part / $totalClips) * 100) : 0;
    $maxDaily = max(1, ...array_column($dailyClips, 'count'));
@endphp

<div class="kk-dashboard">
    {{-- Greeting Card --}}
    <section class="kk-greeting panel">
        <div class="kk-greeting-left">
            <span class="kk-avatar" aria-hidden="true">{{ $initial }}</span>
            <div>
                <div class="kk-greeting-title">
                    <h1>Halo, {{ $admin->email }}</h1>
                    <span class="kk-role-badge">{{ strtoupper($admin->role) }}</span>
                </div>
                <p class="muted">{{ $todayLabel }} · Ringkasan progres rekaman dan aktivitas QC hari ini.</p>
            </div>
        </div>
        <div class="actions">
            <a class="button primary" href="{{ route('admin.clips', ['status' => 'pending']) }}">Buka Rekaman</a>
        </div>
    </section>

    {{-- Hero Row: Blue Gradient Card + Progress Card --}}
    <div class="kk-hero-grid">
        <section class="kk-hero-card" aria-labelledby="hero-total-label">
            <div class="kk-hero-top">
                <span class="kk-hero-kicker" id="hero-total-label">● GLOBAL REKAMAN TERINDEX</span>
                <span class="kk-glass-pill">{{ number_format($activeContributors, 0, ',', '.') }} Kontributor Aktif</span>
            </div>
            <div class="kk-hero-value-row">
                <strong class="kk-hero-number" data-count-to="{{ $totalClips }}" data-count-suffix=" Klip">{{ number_format($totalClips, 0, ',', '.') }} Klip</strong>
                <span class="kk-hero-status-pill">✓ {{ number_format($approved, 0, ',', '.') }} APPROVED</span>
            </div>
            <p class="kk-hero-sub">Total rekaman yang diterima dan diindeks di KameraKita Mobile.</p>

            <div class="kk-hero-queues">
                <a class="kk-queue-box" href="{{ route('admin.clips', ['status' => 'pending']) }}">
                    <span class="kk-queue-label"><i class="dot dot-amber"></i> PENDING</span>
                    <strong>{{ number_format($pending, 0, ',', '.') }} Klip</strong>
                </a>
                <a class="kk-queue-box" href="{{ route('admin.clips', ['status' => 'revision_requested']) }}">
                    <span class="kk-queue-label"><i class="dot dot-sky"></i> PERLU REVISI</span>
                    <strong>{{ number_format($revision, 0, ',', '.') }} Klip</strong>
                </a>
                <a class="kk-queue-box" href="{{ route('admin.clips', ['status' => 'rejected']) }}">
                    <span class="kk-queue-label"><i class="dot dot-rose"></i> DITOLAK</span>
                    <strong>{{ number_format($rejected, 0, ',', '.') }} Klip</strong>
                </a>
            </div>

            <div class="kk-hero-actions">
                <a class="kk-btn-white" href="{{ route('admin.clips') }}">Daftar Rekaman</a>
                <a class="kk-btn-glass" href="{{ route('admin.clips.export') }}">Unduh Laporan CSV</a>
            </div>
        </section>

        <section class="panel padded kk-progress-card">
            <header class="kk-card-head">
                <span class="kk-section-kicker">KUALITAS &amp; VALIDASI</span>
                <span class="badge approved">Approved &amp; IMU</span>
            </header>
            <div class="kk-progress-list">
                <div class="kk-progress-item">
                    <div class="kk-progress-row">
                        <strong>Lolos QC (Approved)</strong>
                        <span><b>{{ $approved }}</b> / {{ $totalClips }} ({{ $pct($approved) }}%)</span>
                    </div>
                    <div class="kk-bar"><span class="kk-bar-fill is-green" style="width: {{ $pct($approved) }}%"></span></div>
                </div>
                <div class="kk-progress-item">
                    <div class="kk-progress-row">
                        <strong>IMU CSV Valid</strong>
                        <span><b>{{ $imuValid }}</b> / {{ $totalClips }} ({{ $pct($imuValid) }}%)</span>
                    </div>
                    <div class="kk-bar"><span class="kk-bar-fill is-blue" style="width: {{ $pct($imuValid) }}%"></span></div>
                </div>
                <div class="kk-progress-item">
                    <div class="kk-progress-row">
                        <strong>Klip Bernarasi</strong>
                        <span><b>{{ $narratedCount }}</b> / {{ $totalClips }} ({{ $pct($narratedCount) }}%)</span>
                    </div>
                    <div class="kk-bar"><span class="kk-bar-fill is-indigo" style="width: {{ $pct($narratedCount) }}%"></span></div>
                </div>
                <div class="kk-progress-item">
                    <div class="kk-progress-row">
                        <strong>Antrean Menunggu QC</strong>
                        <span><b>{{ $pending }}</b> / {{ $totalClips }} ({{ $pct($pending) }}%)</span>
                    </div>
                    <div class="kk-bar"><span class="kk-bar-fill is-amber" style="width: {{ $pct($pending) }}%"></span></div>
                </div>
            </div>
        </section>
    </div>

    {{-- Analytics & Charts --}}
    <div class="kk-section-label">ANALISIS &amp; GRAFIK KINERJA</div>
    <div class="kk-analytics-grid">
        <section class="panel padded">
            <header class="kk-card-head">
                <div>
                    <h2>Rekaman Masuk (7 Hari Terakhir)</h2>
                    <p class="muted">Distribusi klip yang diterima per hari · WITA</p>
                </div>
                <span class="badge">Harian</span>
            </header>
            <div class="kk-chart" role="img" aria-label="Grafik rekaman masuk 7 hari terakhir">
                @foreach($dailyClips as $day)
                    @php $h = $day['count'] > 0 ? max(12, (int) round(($day['count'] / $maxDaily) * 100)) : 4; @endphp
                    <div class="kk-chart-col">
                        <span class="kk-chart-val">{{ $day['count'] }}</span>
                        <div class="kk-chart-track">
                            <span class="kk-chart-bar @if($day['count'] === 0) is-empty @endif" style="height: {{ $h }}%"></span>
                        </div>
                        <span class="kk-chart-lbl">{{ $day['label'] }}</span>
                    </div>
                @endforeach
            </div>
        </section>

        <section class="panel">
            <header class="section-heading">
                <div>
                    <h2>Aktivitas QC Terbaru</h2>
                    <p class="muted">Keputusan peninjauan terakhir · WITA</p>
                </div>
                <a href="{{ route('admin.clips') }}">Semua</a>
            </header>
            @if($recentReviews->isEmpty())
                <p class="empty">Belum ada keputusan QC.</p>
            @else
                <ol class="dashboard-events">
                    @foreach($recentReviews as $review)
                        <li>
                            <a href="{{ route('admin.clips.show', ['clip' => $review->clip_id, 'revisi' => $review->hash]) }}">{{ $review->task_name }}</a>
                            <div class="dashboard-event-meta">
                                <span class="badge {{ $review->decision }}">{{ App\Models\QcReview::LABELS[$review->decision] }}</span>
                                <time datetime="{{ $review->created_at->toAtomString() }}">{{ $review->created_at->setTimezone('Asia/Makassar')->format('d/m H:i') }}</time>
                            </div>
                        </li>
                    @endforeach
                </ol>
            @endif
        </section>
    </div>

    {{-- Pending Queue --}}
    <section class="panel">
        <header class="section-heading">
            <h2>Antrean QC Menunggu Keputusan</h2>
            <a href="{{ route('admin.clips', ['status' => 'pending']) }}">Lihat semua antrean</a>
        </header>
        @include('admin.partials.clip-table', ['empty' => 'Antrean QC kosong.'])
    </section>

    {{-- System Stats Row --}}
    <div class="kk-section-label">STATISTIK STRUKTUR SISTEM</div>
    <div class="kk-stats-grid">
        <div class="panel kk-stat-tile">
            <div>
                <span class="kk-stat-kicker">TOTAL KONTRIBUTOR</span>
                <strong data-count-to="{{ $totalContributors }}">{{ number_format($totalContributors, 0, ',', '.') }}</strong>
                <span class="muted">Akun Mobile Terdaftar</span>
            </div>
            <svg class="kk-spark" viewBox="0 0 72 26" fill="none" aria-hidden="true">
                <path d="M2 20 C16 18, 22 9, 36 13 C48 16, 56 6, 70 4" stroke="#6366f1" stroke-width="2" stroke-linecap="round"/>
                <circle cx="70" cy="4" r="3" fill="#6366f1"/>
            </svg>
        </div>
        <div class="panel kk-stat-tile">
            <div>
                <span class="kk-stat-kicker">TOTAL REKAMAN</span>
                <strong data-count-to="{{ $totalClips }}">{{ number_format($totalClips, 0, ',', '.') }}</strong>
                <span class="muted">Klip Terindeks</span>
            </div>
            <svg class="kk-spark" viewBox="0 0 72 26" fill="none" aria-hidden="true">
                <path d="M2 22 C18 20, 28 14, 40 16 C52 18, 60 8, 70 6" stroke="#2563eb" stroke-width="2" stroke-linecap="round"/>
                <circle cx="70" cy="6" r="3" fill="#2563eb"/>
            </svg>
        </div>
        <div class="panel kk-stat-tile">
            <div>
                <span class="kk-stat-kicker">SYSTEM ENGINE</span>
                <strong>Laravel {{ app()->version() }}</strong>
                <span class="badge">● Engine Active</span>
            </div>
            <span class="kk-stat-icon is-purple" aria-hidden="true">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.65 1.65 0 00.33 1.82l.06.06a2 2 0 01-2.83 2.83l-.06-.06a1.65 1.65 0 00-1.82-.33 1.65 1.65 0 00-1 1.51V21a2 2 0 01-4 0v-.09A1.65 1.65 0 009 19.4a1.65 1.65 0 00-1.82.33l-.06.06a2 2 0 01-2.83-2.83l.06-.06a1.65 1.65 0 00.33-1.82 1.65 1.65 0 00-1.51-1H3a2 2 0 010-4h.09A1.65 1.65 0 004.6 9a1.65 1.65 0 00-.33-1.82l-.06-.06a2 2 0 012.83-2.83l.06.06a1.65 1.65 0 001.82.33H9a1.65 1.65 0 001-1.51V3a2 2 0 014 0v.09a1.65 1.65 0 001 1.51 1.65 1.65 0 001.82-.33l.06-.06a2 2 0 012.83 2.83l-.06.06a1.65 1.65 0 00-.33 1.82V9a1.65 1.65 0 001.51 1H21a2 2 0 010 4h-.09a1.65 1.65 0 00-1.51 1z"/></svg>
            </span>
        </div>
        <div class="panel kk-stat-tile">
            <div>
                <span class="kk-stat-kicker">STATUS SERVER</span>
                <span class="badge approved">● SECURED</span>
                <span class="muted">Proteksi &amp; Auth Aktif</span>
            </div>
            <span class="kk-stat-icon is-green" aria-hidden="true">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/></svg>
            </span>
        </div>
    </div>
</div>
@endsection
