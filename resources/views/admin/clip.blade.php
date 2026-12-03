@extends('admin.layout')
@section('title', $revision->task_name)
@section('content')
@php
    $artifactUrl = fn ($artifact) => route('admin.clips.artifact', [$clip, $revision->hash, $artifact]);
    $decision = $latest?->decision ?? 'pending';
@endphp
<a class="back" href="{{ route('admin.clips') }}">← Daftar rekaman</a>
<header class="page-heading">
    <div>
        <h1>{{ $revision->task_name }}</h1>
        <p>{{ $clip->owner->name }} · {{ $clip->received_at->setTimezone('Asia/Makassar')->format('d/m/Y H:i') }} WITA</p>
    </div>
    <div class="actions">
        @if($clip->synthetic)<span class="badge pending">Data tes</span>@endif
        <span class="badge {{ $decision }}">{{ App\Models\QcReview::LABELS[$decision] }}</span>
    </div>
</header>
<div class="review-grid">
    <section class="panel padded">
        <h2>Video dan revisi</h2>
        <form class="revision-picker" method="get" action="{{ route('admin.clips.show', $clip) }}">
            <label for="revisi">Pilih revisi</label>
            <div class="actions">
                <select id="revisi" name="revisi">
                    @foreach($revisions as $version)
                    <option value="{{ $version->hash }}" @selected($revision->is($version))>{{ $version->narrated ? 'Bernarasi' : 'Asli' }} · {{ substr($version->hash, 0, 12) }}{{ $version->hash === $clip->active_hash ? ' · Aktif' : '' }}</option>
                    @endforeach
                </select>
                <button type="submit">Buka</button>
            </div>
        </form>
        @can('download', $clip)
            @if($hasSelectedVideo)
            <video class="video" aria-label="{{ $revision->narrated ? 'Video bernarasi' : 'Video asli' }}" controls preload="metadata" playsinline src="{{ $artifactUrl($revision->narrated ? 'narration' : 'original') }}"></video>
            @else
            <p class="notice failure">Video revisi ini tidak tersedia di arsip.</p>
            @endif
            <div class="downloads">
                @if($hasSelectedVideo)<a href="{{ $artifactUrl($revision->narrated ? 'narration' : 'original') }}" download="{{ $revision->narrated ? 'narasi.mp4' : 'asli.mp4' }}">Unduh {{ $revision->narrated ? 'video bernarasi' : 'video asli' }}</a>@endif
                @if($revision->narrated && $hasOriginal)<a href="{{ $artifactUrl('original') }}" download="asli.mp4">Unduh sumber asli</a>@endif
                <a class="button" href="{{ route('admin.clips.bundle', [$clip, $revision->hash]) }}">Unduh Paket ZIP</a>
            </div>
            @if($revision->narrated && $hasOriginal)
            <details><summary>Putar sumber asli</summary>
                <video class="video" aria-label="Video sumber asli" controls preload="none" playsinline src="{{ $artifactUrl('original') }}"></video>
            </details>
            @endif
        @else
            <p class="empty">Pemutaran dan unduhan tersedia bagi reviewer dan administrator.</p>
        @endcan
        <p class="mono muted">Klip {{ $clip->uuid }}</p>
        <p class="mono muted">Revisi {{ $revision->hash }}</p>
        <p class="muted">Unggahan diterima.</p>
        <p class="muted">Klip pilot ini belum ditautkan ke proyek, penugasan, atau versi SOP.</p>
    </section>
    <section class="panel padded">
        <h2>Keputusan QC</h2>
        <p class="muted">Keputusan disimpan untuk revisi yang sedang dibuka.</p>
        @can('review', $clip)
        <form method="post" class="stack" action="{{ route('admin.clips.review', [$clip, $revision->hash]) }}">
            @csrf
            <label for="decision">Keputusan</label>
            <select id="decision" name="decision" required @error('decision') aria-invalid="true" @enderror>
                <option value="">Pilih keputusan</option>
                @foreach(array_slice(App\Models\QcReview::LABELS, 1, null, true) as $key => $label)
                    <option value="{{ $key }}" @selected(old('decision') === $key)>{{ $label }}</option>
                @endforeach
            </select>
            @error('decision')<span class="field-error">{{ $message }}</span>@enderror
            <label for="reason">Alasan</label>
            <textarea id="reason" name="reason" rows="4" maxlength="2000" aria-describedby="reason-hint" @error('reason') aria-invalid="true" @enderror>{{ old('reason') }}</textarea>
            <span class="muted" id="reason-hint">Wajib untuk Perlu revisi dan Ditolak.</span>
            @error('reason')<span class="field-error">{{ $message }}</span>@enderror
            <button class="primary" type="submit">Simpan keputusan</button>
        </form>
        @endcan
        <h3>Riwayat keputusan</h3>
        @forelse($history as $review)
            <article class="history">
                <span class="badge {{ $review->decision }}">{{ App\Models\QcReview::LABELS[$review->decision] }}</span>
                <p class="muted">{{ $review->reviewer->email }} · {{ $review->created_at->setTimezone('Asia/Makassar')->format('d/m/Y H:i') }} WITA</p>
                @if($review->reason)<p>{{ $review->reason }}</p>@endif
            </article>
        @empty
            <p class="muted">Belum ada keputusan untuk revisi ini.</p>
        @endforelse
        {{ $history->links('admin.partials.pagination') }}
    </section>
    <section class="panel padded">
        <h2>Metadata</h2>
        @if($documents['metadata'] !== null)
            <dl class="metadata">
            @foreach(['category' => 'Kategori', 'workplace_type' => 'Jenis tempat kerja', 'country' => 'Negara', 'recorder_role' => 'Peran perekam', 'device' => 'Perangkat', 'duration' => 'Durasi (detik)', 'resolution' => 'Resolusi', 'fps' => 'FPS'] as $field => $label)
                <div><dt>{{ $label }}</dt><dd>{{ is_scalar($documents['metadata'][$field] ?? null) ? $documents['metadata'][$field] : '—' }}</dd></div>
            @endforeach
            </dl>
        @else
            <p class="notice failure">Metadata arsip tidak tersedia.</p>
        @endif
        @can('download', $clip)
            @if($documents['metadata'] !== null)<a href="{{ $artifactUrl('metadata') }}">Unduh metadata JSON</a>@endif
            @if($hasManifest)<a class="inline-link" href="{{ $artifactUrl('manifest') }}">Unduh manifest</a>@endif
        @endcan
    </section>
    <section class="panel padded">
        <h2>IMU dan persetujuan</h2>
        <p>Validasi CSV di server @include('admin.partials.imu', ['imuStatus' => $hasImu ? $revision->imu_status : 'unchecked'])</p>
        @if($hasImu && $revision->imu_status === 'valid')<p class="muted">CSV berisi sampel ACCEL dan GYRO dengan timestamp berurutan per kanal.</p>@endif
        @can('download', $clip)
            @if($hasImu)<a href="{{ $artifactUrl('imu') }}">Unduh CSV IMU</a>@else<p class="muted">Berkas CSV IMU tidak tersedia.</p>@endif
        @endcan
        <h3>Dokumen persetujuan</h3>
        @if(count($consents))
            <p>{{ count($consents) }} dokumen tersedia.</p>
            @can('download', $clip)
                <ul>
                @foreach($consents as $name)<li><a href="{{ $artifactUrl($name) }}">Unduh persetujuan {{ $loop->iteration }} ({{ strtoupper(pathinfo($name, PATHINFO_EXTENSION)) }})</a></li>@endforeach
                </ul>
            @endcan
        @else
            <p class="muted">Belum ada dokumen pada revisi ini.</p>
        @endif
        @foreach(['inspection' => 'Inspeksi yang dilaporkan APK', 'review' => 'Peninjauan yang dilaporkan APK'] as $name => $label)
            <details>
                <summary>{{ $label }}</summary>
                @if($documents[$name] !== null)
                    <pre>{{ json_encode((object) $documents[$name], JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE) }}</pre>
                    @can('download', $clip)<a href="{{ $artifactUrl($name) }}">Unduh JSON</a>@endcan
                @else
                    <p class="muted">Berkas laporan APK tidak tersedia.</p>
                @endif
            </details>
        @endforeach
    </section>
</div>
@endsection
