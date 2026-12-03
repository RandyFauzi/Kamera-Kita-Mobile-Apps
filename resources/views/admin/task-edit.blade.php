@extends('admin.layout')
@section('title', 'Edit Task')
@section('content')
<div class="kk-dashboard">
    <a class="back" href="{{ route('admin.tasks') }}">← Kembali ke Daftar Task</a>
    <div class="review-grid">
        <section class="panel padded">
            <header class="kk-card-head">
                <div>
                    <h2>Edit Task: {{ $task->task_name }}</h2>
                    <p class="muted">Perubahan akan langsung berlaku pada endpoint `/api/mobile/skilled-trade/tasks`.</p>
                </div>
                <span class="badge {{ $task->active ? 'approved' : 'rejected' }}">{{ $task->active ? 'Aktif' : 'Nonaktif' }}</span>
            </header>
            @include('admin.partials.task-form', ['task' => $task])
        </section>

        <section class="panel padded">
            <h2>Tindakan Lain</h2>
            <p class="muted">Hapus task jika sudah tidak diperlukan lagi di aplikasi Mobile.</p>
            <form method="post" action="{{ route('admin.tasks.destroy', $task) }}" onsubmit="return confirm('Hapus task ini secara permanen?');">
                @csrf
                @method('DELETE')
                <button type="submit" class="button" style="color:#991b1b; border-color:#fecaca;">Hapus Task</button>
            </form>
        </section>
    </div>
</div>
@endsection
