@php
    $editing = isset($task);
    $defaultDomain = old('domain', $task->domain ?? ($selectedDomain ?? 'industrial'));
    $stepsValue = old('steps_text', $editing ? implode("\n", $task->steps ?? []) : "Siapkan peralatan dan area kerja\nLakukan tugas dengan kedua tangan terlihat\nPeriksa hasil akhir sebelum menghentikan rekaman");
    $dontsValue = old('donts_text', $editing ? implode("\n", $task->donts ?? []) : "Jangan menutup area tangan dari kamera\nJangan menampakkan data pribadi atau wajah orang lain tanpa persetujuan");
@endphp
<form method="post" class="kk-modal-form" action="{{ $editing ? route('admin.tasks.update', $task) : route('admin.tasks.store') }}">
    @csrf
    @if($editing) @method('PUT') @endif

    <div class="kk-field-row-3">
        <div class="kk-field">
            <label for="domain">Grup Utama</label>
            <select id="domain" name="domain" required>
                @foreach(App\Models\SkilledTradeTask::DOMAINS as $key => $label)
                    <option value="{{ $key }}" @selected($defaultDomain === $key)>{{ $label }}</option>
                @endforeach
            </select>
            @error('domain')<span class="field-error">{{ $message }}</span>@enderror
        </div>
        <div class="kk-field">
            <label for="task_name">Judul Task</label>
            <input id="task_name" name="task_name" value="{{ old('task_name', $task->task_name ?? '') }}" placeholder="Contoh: Woodworking" maxlength="120" required>
            @error('task_name')<span class="field-error">{{ $message }}</span>@enderror
        </div>
        <div class="kk-field">
            <label for="category">Kategori</label>
            <select id="category" name="category" required>
                <option value="">Pilih kategori</option>
                @foreach($categories as $cat)
                    <option value="{{ $cat }}" @selected(old('category', $task->category ?? '') === $cat)>{{ $cat }}</option>
                @endforeach
            </select>
            @error('category')<span class="field-error">{{ $message }}</span>@enderror
        </div>
    </div>

    <div class="kk-field">
        <label for="description">Deskripsi Task</label>
        <textarea id="description" name="description" rows="2" maxlength="2000" placeholder="Ringkasan singkat tujuan &amp; objek perekaman...">{{ old('description', $task->description ?? '') }}</textarea>
        @error('description')<span class="field-error">{{ $message }}</span>@enderror
    </div>

    <div class="kk-field-row-3">
        <div class="kk-field">
            <label for="estimated_minutes">Estimasi (menit)</label>
            <input id="estimated_minutes" name="estimated_minutes" type="number" min="1" max="240" value="{{ old('estimated_minutes', $task->estimated_minutes ?? 10) }}" required>
        </div>
        <div class="kk-field">
            <label for="max_duration_minutes">Maksimal (menit)</label>
            <input id="max_duration_minutes" name="max_duration_minutes" type="number" min="1" max="480" value="{{ old('max_duration_minutes', $task->max_duration_minutes ?? 20) }}" required>
            @error('max_duration_minutes')<span class="field-error">{{ $message }}</span>@enderror
        </div>
        <div class="kk-field">
            <label for="sort_order">Urutan Tampil</label>
            <input id="sort_order" name="sort_order" type="number" min="0" max="9999" value="{{ old('sort_order', $task->sort_order ?? 0) }}">
        </div>
    </div>

    <div class="kk-field-row">
        <div class="kk-field">
            <label for="team_name">Nama Tim / Proyek</label>
            <input id="team_name" name="team_name" value="{{ old('team_name', $task->team_name ?? 'Pilot 1618 · KameraKita AI') }}" maxlength="120">
        </div>
        <div class="kk-field">
            <label for="video_preview_url">URL Video Contoh (opsional)</label>
            <input id="video_preview_url" name="video_preview_url" type="url" value="{{ old('video_preview_url', $task->video_preview_url ?? '') }}" placeholder="https://...">
        </div>
    </div>

    <div class="kk-field-row">
        <div class="kk-field">
            <label for="steps_text">Langkah Pengerjaan / SOP (1 baris = 1 langkah)</label>
            <textarea id="steps_text" name="steps_text" rows="4" required>{{ $stepsValue }}</textarea>
            @error('steps_text')<span class="field-error">{{ $message }}</span>@enderror
        </div>
        <div class="kk-field">
            <label for="donts_text">Larangan / Yang Dihindari (1 baris = 1 poin)</label>
            <textarea id="donts_text" name="donts_text" rows="4" required>{{ $dontsValue }}</textarea>
            @error('donts_text')<span class="field-error">{{ $message }}</span>@enderror
        </div>
    </div>

    <label class="kk-checkbox-row">
        <input type="hidden" name="active" value="0">
        <input type="checkbox" name="active" value="1" @checked(old('active', $task->active ?? true))>
        <span>Tampilkan task ini di aplikasi KameraKita Mobile</span>
    </label>

    <footer class="kk-modal-foot">
        @if($editing)
            <a class="button" href="{{ route('admin.tasks') }}">Batal</a>
        @else
            <button type="button" class="button" data-modal-close>Batal</button>
        @endif
        <button class="primary" type="submit">{{ $editing ? 'Simpan Perubahan' : 'Simpan Task Baru' }}</button>
    </footer>
</form>
