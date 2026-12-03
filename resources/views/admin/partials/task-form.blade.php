@php
    $editing = isset($task);
    $stepsValue = old('steps_text', $editing ? implode("\n", $task->steps ?? []) : "Siapkan peralatan dan area kerja\nLakukan tugas dengan kedua tangan terlihat\nPeriksa hasil akhir sebelum menghentikan rekaman");
    $dontsValue = old('donts_text', $editing ? implode("\n", $task->donts ?? []) : "Jangan menutup area tangan dari kamera\nJangan menampakkan data pribadi atau wajah orang lain tanpa persetujuan");
@endphp
<form method="post" class="stack" action="{{ $editing ? route('admin.tasks.update', $task) : route('admin.tasks.store') }}">
    @csrf
    @if($editing) @method('PUT') @endif

    <label for="task_name">Judul Task</label>
    <input id="task_name" name="task_name" value="{{ old('task_name', $task->task_name ?? '') }}" placeholder="Contoh: Woodworking" maxlength="120" required>
    @error('task_name')<span class="field-error">{{ $message }}</span>@enderror

    <label for="category">Kategori</label>
    <select id="category" name="category" required>
        <option value="">Pilih kategori</option>
        @foreach($categories as $cat)
            <option value="{{ $cat }}" @selected(old('category', $task->category ?? '') === $cat)>{{ $cat }}</option>
        @endforeach
    </select>
    @error('category')<span class="field-error">{{ $message }}</span>@enderror

    <label for="description">Deskripsi Task</label>
    <textarea id="description" name="description" rows="2" maxlength="2000" placeholder="Ringkasan singkat tujuan & objek perekaman...">{{ old('description', $task->description ?? '') }}</textarea>
    @error('description')<span class="field-error">{{ $message }}</span>@enderror

    <div style="display:grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: .65rem;">
        <div>
            <label for="estimated_minutes">Estimasi (menit)</label>
            <input id="estimated_minutes" name="estimated_minutes" type="number" min="1" max="240" value="{{ old('estimated_minutes', $task->estimated_minutes ?? 10) }}" required>
        </div>
        <div>
            <label for="max_duration_minutes">Maksimal (menit)</label>
            <input id="max_duration_minutes" name="max_duration_minutes" type="number" min="1" max="480" value="{{ old('max_duration_minutes', $task->max_duration_minutes ?? 20) }}" required>
        </div>
    </div>
    @error('max_duration_minutes')<span class="field-error">{{ $message }}</span>@enderror

    <label for="team_name">Nama Tim / Proyek</label>
    <input id="team_name" name="team_name" value="{{ old('team_name', $task->team_name ?? 'Pilot 1618 · KameraKita AI') }}" maxlength="120">

    <label for="video_preview_url">URL Video Contoh (opsional)</label>
    <input id="video_preview_url" name="video_preview_url" type="url" value="{{ old('video_preview_url', $task->video_preview_url ?? '') }}" placeholder="https://...">

    <label for="steps_text">Langkah Pengerjaan / SOP (1 baris = 1 langkah)</label>
    <textarea id="steps_text" name="steps_text" rows="4" required>{{ $stepsValue }}</textarea>
    @error('steps_text')<span class="field-error">{{ $message }}</span>@enderror

    <label for="donts_text">Larangan / Yang Dihindari (1 baris = 1 poin)</label>
    <textarea id="donts_text" name="donts_text" rows="3" required>{{ $dontsValue }}</textarea>
    @error('donts_text')<span class="field-error">{{ $message }}</span>@enderror

    <div style="display:grid; grid-template-columns: 1fr auto; gap: .65rem; align-items: center;">
        <label style="display:flex; align-items:center; gap:.5rem; font-weight:500;">
            <input type="hidden" name="active" value="0">
            <input type="checkbox" name="active" value="1" style="width:auto; min-height:0;" @checked(old('active', $task->active ?? true))>
            Tampilkan di Aplikasi Mobile
        </label>
        <input name="sort_order" type="number" min="0" max="9999" value="{{ old('sort_order', $task->sort_order ?? 0) }}" style="width:5.5rem;" title="Urutan tampil" aria-label="Urutan tampil">
    </div>

    <div class="actions" style="margin-top:.5rem;">
        <button class="primary" type="submit">{{ $editing ? 'Simpan Perubahan' : 'Tambah Task' }}</button>
        @if($editing)
            <a class="button" href="{{ route('admin.tasks') }}">Batal</a>
        @endif
    </div>
</form>
