@extends('admin.layout')
@section('title', 'Ringkasan')
@section('content')
<div class="dashboard-grid">
    <div class="dashboard-workspace">
        <form class="dashboard-search" action="{{ route('admin.clips') }}" method="get" role="search" aria-label="Cari rekaman">
            <input type="search" name="q" aria-label="Tugas, kontributor, atau UUID" placeholder="Cari tugas, kontributor, atau UUID" maxlength="120">
            <button type="submit">Cari</button>
        </form>
        <header class="dashboard-banner">
            <div>
                <h1>Ringkasan rekaman</h1>
                <p>{{ number_format($counts['pending'] ?? 0, 0, ',', '.') }} klip menunggu keputusan QC.</p>
                <a class="button dashboard-queue" href="{{ route('admin.clips', ['status' => 'pending']) }}">Buka antrean</a>
            </div>
            <img src="{{ asset('kamerakita-login-camera.png') }}" alt="" width="1024" height="1024">
        </header>
        <section aria-labelledby="dashboard-status">
            <h2 id="dashboard-status">Status rekaman</h2>
            <div class="metrics dashboard-metrics">
                @foreach(['total' => 'Klip masuk'] + App\Models\QcReview::LABELS as $key => $label)
                    <a class="metric metric-{{ $key }}" href="{{ route('admin.clips', $key === 'total' ? [] : ['status' => $key]) }}">
                        <strong>{{ number_format($key === 'total' ? $counts->sum() : ($counts[$key] ?? 0), 0, ',', '.') }}</strong>
                        <span>{{ $label }}</span>
                    </a>
                @endforeach
            </div>
        </section>
        <section class="panel">
            <header class="section-heading">
                <h2>Antrean QC</h2>
                <a href="{{ route('admin.clips') }}">Semua rekaman</a>
            </header>
            @include('admin.partials.clip-table', ['empty' => 'Antrean QC kosong.'])
        </section>
    </div>
    <aside class="panel dashboard-activity" aria-labelledby="dashboard-activity-title">
        <header class="section-heading">
            <div><h2 id="dashboard-activity-title">Aktivitas QC</h2><p>Keputusan terbaru · WITA</p></div>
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
    </aside>
</div>
@endsection
