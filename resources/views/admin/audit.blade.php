@extends('admin.layout')
@section('title', 'Log Audit')
@section('content')
<header class="page-heading">
    <p class="muted">Riwayat tindakan administrator dan reviewer pada sistem KameraKita Mobile.</p>
</header>

<section class="panel">
    <header class="section-heading">
        <h2>Aktivitas terbaru</h2>
        <span class="badge">{{ number_format($events->total(), 0, ',', '.') }} entri</span>
    </header>
    @if($events->isEmpty())
        <p class="empty">Belum ada catatan audit.</p>
    @else
        <div class="kk-table-wrap">
        <table class="data">
            <thead>
                <tr>
                    <th scope="col">Waktu (WITA)</th>
                    <th scope="col">Admin</th>
                    <th scope="col">Aksi</th>
                    <th scope="col">Subjek</th>
                    <th scope="col">Detail</th>
                </tr>
            </thead>
            <tbody>
            @foreach($events as $event)
                <tr>
                    <td>
                        <span class="mobile-label">Waktu (WITA)</span>
                        {{ \Carbon\CarbonImmutable::parse($event->created_at)->setTimezone('Asia/Makassar')->format('d/m/Y H:i:s') }}
                    </td>
                    <td>
                        <span class="mobile-label">Admin</span>
                        {{ $event->admin_email ?? '—' }}
                        @if($event->admin_role)<div class="row-meta">{{ $event->admin_role }}</div>@endif
                    </td>
                    <td><span class="mobile-label">Aksi</span><span class="badge">{{ $event->action }}</span></td>
                    <td><span class="mobile-label">Subjek</span><span class="mono">{{ $event->subject_type }} #{{ $event->subject_id }}</span></td>
                    <td><span class="mobile-label">Detail</span><span class="mono">{{ $event->details }}</span></td>
                </tr>
            @endforeach
            </tbody>
        </table>
        </div>
    @endif
    {{ $events->links('admin.partials.pagination') }}
</section>
@endsection
