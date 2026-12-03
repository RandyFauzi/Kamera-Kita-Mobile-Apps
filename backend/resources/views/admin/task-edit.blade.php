@extends('admin.layout')
@section('title', 'Edit Task')
@section('content')
<div class="kk-dashboard">
    <header class="page-heading">
        <div class="actions">
            <a class="button btn-sm" href="{{ route('admin.tasks', ['domain' => $task->domain]) }}">
                <svg class="btn-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M19 12H5M12 19l-7-7 7-7"/></svg>
                <span>Kembali ke {{ $domains[$task->domain] ?? 'Daftar Task' }}</span>
            </a>
            <span class="muted">/</span>
            <strong>{{ $task->task_name }}</strong>
        </div>
        <div class="actions">
            <span class="badge {{ $task->active ? 'approved' : 'rejected' }}">{{ $task->active ? '● Aktif di Mobile' : '● Nonaktif' }}</span>
        </div>
    </header>

    <div class="review-grid">
        <section class="panel">
            <header class="section-heading">
                <div>
                    <h2>Detail &amp; Panduan SOP Task</h2>
                    <p class="muted">Perubahan tersinkron otomatis ke endpoint <code>/api/mobile/skilled-trade/tasks</code>.</p>
                </div>
            </header>
            @include('admin.partials.task-form', ['task' => $task])
        </section>

        <aside style="display:grid; gap: 1rem;">
            {{-- Mobile Preview Card --}}
            <section class="panel padded">
                <header class="kk-card-head">
                    <span class="kk-section-kicker">PRATINJAU DI APLIKASI MOBILE</span>
                    <span class="badge">Preview</span>
                </header>
                <div class="kk-mobile-preview">
                    <div class="kk-preview-banner">
                        <span class="kk-preview-pill">{{ $task->category }}</span>
                        <strong>{{ $task->task_name }}</strong>
                        <span>{{ $task->team_name }}</span>
                    </div>
                    <div class="kk-preview-body">
                        @if($task->description)
                            <p class="muted">{{ $task->description }}</p>
                        @endif
                        <div class="kk-preview-meta">
                            <span>{{ $task->estimated_minutes }}–{{ $task->max_duration_minutes }} menit</span>
                            <span>·</span>
                            <span>{{ count($task->steps ?? []) }} langkah</span>
                            <span>·</span>
                            <span>{{ count($task->donts ?? []) }} larangan</span>
                        </div>
                    </div>
                </div>
            </section>

            {{-- Status & Metadata --}}
            <section class="panel padded">
                <header class="kk-card-head">
                    <span class="kk-section-kicker">STATUS &amp; VISIBILITAS</span>
                </header>
                <dl class="metadata" style="margin-bottom: 1rem;">
                    <div><dt>ID Task</dt><dd class="mono">#{{ $task->id }}</dd></div>
                    <div><dt>Urutan</dt><dd>{{ $task->sort_order }}</dd></div>
                    <div><dt>Diperbarui</dt><dd>{{ $task->updated_at?->setTimezone('Asia/Makassar')->format('d/m/Y H:i') }} WITA</dd></div>
                    <div><dt>Visibilitas</dt><dd>{{ $task->active ? 'Tampil' : 'Tersembunyi' }}</dd></div>
                </dl>
                <form method="post" action="{{ route('admin.tasks.toggle', $task) }}">
                    @csrf
                    @method('PATCH')
                    <button type="submit" class="button" style="width:100%;">
                        {{ $task->active ? 'Nonaktifkan dari Aplikasi' : 'Aktifkan di Aplikasi' }}
                    </button>
                </form>
            </section>

            {{-- Danger Zone --}}
            <section class="panel padded kk-danger-panel">
                <header class="kk-card-head" style="margin-bottom: .4rem;">
                    <h2 style="color:#991b1b;">Zona Berbahaya</h2>
                </header>
                <p class="muted" style="margin-bottom: .85rem;">Menghapus task akan menghilangkannya dari katalog aplikasi Mobile secara permanen.</p>
                <form method="post" action="{{ route('admin.tasks.destroy', $task) }}" onsubmit="return confirm('Hapus task ini secara permanen?');">
                    @csrf
                    @method('DELETE')
                    <button type="submit" class="button kk-btn-danger" style="width:100%;">Hapus Task Permanen</button>
                </form>
            </section>
        </aside>
    </div>
</div>
@endsection
