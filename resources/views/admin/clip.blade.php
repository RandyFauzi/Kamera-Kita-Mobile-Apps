@extends('admin.layout')
@section('title', 'Detail Rekaman')
@section('content')
@php
    $artifactUrl = fn ($artifact) => route('admin.clips.artifact', [$clip, $revision->hash, $artifact]);
    $decision = $latest?->decision ?? 'pending';
    $selectedDecision = old('decision', '');
    $revisionLabel = ($revision->narrated ? 'Bernarasi' : 'Asli')
        .' · '.substr($revision->hash, 0, 12)
        .($revision->hash === $clip->active_hash ? ' · Aktif' : '');
@endphp

<div class="kk-dashboard">
    {{-- Top Navigation & Compact Summary Header --}}
    <div class="kk-clip-top">
        <a class="kk-back-pill" href="{{ route('admin.clips') }}">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M19 12H5M12 19l-7-7 7-7"/></svg>
            <span>Daftar Rekaman</span>
        </a>
    </div>

    <header class="panel kk-clip-hero">
        <div class="kk-clip-hero-main">
            <div class="kk-clip-title-row">
                <h1>{{ $revision->task_name }}</h1>
                <span class="badge {{ $decision }}">{{ App\Models\QcReview::LABELS[$decision] }}</span>
                @if($clip->synthetic)<span class="badge pending">Data tes</span>@endif
            </div>
            <div class="kk-clip-submeta">
                <span>{{ $clip->owner->name }}</span>
                <span aria-hidden="true">·</span>
                <span>{{ $clip->received_at->setTimezone('Asia/Makassar')->format('d/m/Y H:i') }} WITA</span>
                <span aria-hidden="true">·</span>
                <span>IMU: @include('admin.partials.imu', ['imuStatus' => $hasImu ? $revision->imu_status : 'unchecked'])</span>
            </div>
        </div>
        <div class="actions">
            @can('view', $clip)
            <a class="btn-sm" href="{{ route('admin.clips.certificate', [$clip, $revision->hash]) }}" target="_blank" rel="noopener">
                <span>Sertifikat Kepemilikan</span>
            </a>
            @endcan
            @can('download', $clip)
            <a class="button" href="{{ route('admin.clips.bundle', [$clip, $revision->hash]) }}">
                <svg class="btn-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 15v4a2 2 0 01-2 2H5a2 2 0 01-2-2v-4M7 10l5 5 5-5M12 15V3"/></svg>
                <span>Unduh Paket ZIP</span>
            </a>
            @endcan
            @can('delete', $clip)
            <button type="button" class="button danger" data-modal-open="modal-delete-clip">
                <svg class="btn-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 6h18M19 6v14a2 2 0 01-2 2H7a2 2 0 01-2-2V6m3 0V4a2 2 0 012-2h4a2 2 0 012 2v2"/></svg>
                <span>Hapus Rekaman</span>
            </button>
            @endcan
        </div>
    </header>

    <div class="kk-clip-layout">
        {{-- Left Column: Video Player + Metadata + Files --}}
        <div class="kk-clip-main">
            <section class="panel kk-clip-card">
                <header class="kk-clip-card-head">
                    <div>
                        <h2>Pemutar Video</h2>
                        <p class="muted">{{ $revision->narrated ? 'Video dengan narasi suara' : 'Video rekaman asli' }}</p>
                    </div>
                    @if($revisions->count() > 1)
                        <form class="kk-rev-inline" method="get" action="{{ route('admin.clips.show', $clip) }}">
                            <label for="revisi" class="sr-only">Pilih revisi</label>
                            <select id="revisi" name="revisi" onchange="this.form.submit()" aria-label="Pilih revisi">
                                @foreach($revisions as $version)
                                <option value="{{ $version->hash }}" @selected($revision->is($version))>{{ $version->narrated ? 'Bernarasi' : 'Asli' }} · {{ substr($version->hash, 0, 12) }}{{ $version->hash === $clip->active_hash ? ' · Aktif' : '' }}</option>
                                @endforeach
                            </select>
                            <noscript><button type="submit" class="btn-sm">Buka</button></noscript>
                        </form>
                    @else
                        <span class="badge">{{ $revisionLabel }}</span>
                    @endif
                </header>

                <div class="kk-clip-body">
                    @can('download', $clip)
                        @if($hasSelectedVideo)
                            <video class="video" aria-label="{{ $revision->narrated ? 'Video bernarasi' : 'Video asli' }}" controls preload="metadata" playsinline src="{{ $artifactUrl($revision->narrated ? 'narration' : 'original') }}"></video>
                        @else
                            <p class="notice failure">Video revisi ini tidak tersedia di arsip.</p>
                        @endif

                        <div class="kk-clip-actions-bar">
                            @if($hasSelectedVideo)
                                <a class="btn-sm" href="{{ $artifactUrl($revision->narrated ? 'narration' : 'original') }}?download=1" download="{{ $fileStem }}{{ $revision->narrated ? '_narrated.mp4' : '.mp4' }}">Unduh {{ $revision->narrated ? 'Video Bernarasi' : 'Video Asli' }}</a>
                            @endif
                            @if($revision->narrated && $hasOriginal)
                                <a class="btn-sm" href="{{ $artifactUrl('original') }}?download=1" download="{{ $fileStem }}.mp4">Unduh Sumber Asli</a>
                            @endif
                            @if($hasImu)
                                <a class="btn-sm" href="{{ $artifactUrl('imu') }}?download=1" download="{{ $fileStem }}_imu.csv">Unduh CSV IMU</a>
                            @endif
                            @if($hasFrameTimestamps)
                                <a class="btn-sm" href="{{ $artifactUrl('frame_timestamps') }}?download=1" download="{{ $fileStem }}_frame_timestamps.csv">Frame Timestamps CSV</a>
                            @endif
                            @if($documents['metadata'] !== null)
                                <a class="btn-sm" href="{{ $artifactUrl('metadata') }}?download=1" download="{{ $fileStem }}_metadata.json">Metadata JSON</a>
                            @endif
                            @if($hasManifest)
                                <a class="btn-sm" href="{{ $artifactUrl('manifest') }}?download=1" download="{{ $fileStem }}_manifest.json">Manifest</a>
                            @endif
                        </div>

                        @if($revision->narrated && $hasOriginal)
                            <details class="kk-clip-details">
                                <summary>Putar video sumber asli (tanpa narasi)</summary>
                                <video class="video" aria-label="Video sumber asli" controls preload="none" playsinline src="{{ $artifactUrl('original') }}"></video>
                            </details>
                        @endif
                    @else
                        <p class="empty">Pemutaran dan unduhan tersedia bagi reviewer dan administrator.</p>
                    @endcan
                </div>
            </section>

            {{-- Metadata & Supporting Info --}}
            <section class="panel kk-clip-card">
                <header class="kk-clip-card-head">
                    <div>
                        <h2>Informasi Rekaman</h2>
                        <p class="muted">Detail perangkat, resolusi, validasi IMU, dan dokumen persetujuan.</p>
                    </div>
                </header>

                <div class="kk-clip-body">
                    @if($documents['metadata'] !== null)
                        <dl class="kk-meta-grid">
                        @foreach(['category' => 'Kategori', 'workplace_type' => 'Tempat Kerja', 'country' => 'Negara', 'recorder_role' => 'Peran Perekam', 'device' => 'Perangkat', 'duration' => 'Durasi (detik)', 'resolution' => 'Resolusi', 'fps' => 'FPS'] as $field => $label)
                            <div class="kk-meta-item">
                                <dt>{{ $label }}</dt>
                                <dd>{{ is_scalar($documents['metadata'][$field] ?? null) ? $documents['metadata'][$field] : '—' }}</dd>
                            </div>
                        @endforeach
                        </dl>
                    @else
                        <p class="notice failure">Metadata arsip tidak tersedia.</p>
                    @endif

                    @if(is_array($manifest))
                        @php
                            $mSync = is_array($manifest['sync'] ?? null) ? $manifest['sync'] : [];
                            $mCam = is_array($manifest['camera'] ?? null) ? $manifest['camera'] : [];
                            $mImu = is_array($manifest['imu'] ?? null) ? $manifest['imu'] : [];
                            $mQual = is_array($manifest['quality'] ?? null) ? $manifest['quality'] : [];
                            $handRatio = isset($mQual['hand_in_frame_ratio']) ? round(((float) $mQual['hand_in_frame_ratio']) * 100, 1).'%' : '—';
                            $facePii = $mQual['face_pii_detected'] ?? null;
                            $blurMean = isset($mQual['blur_score_mean']) ? number_format((float) $mQual['blur_score_mean'], 1) : '—';
                        @endphp
                        <div class="kk-clip-subbox" style="margin-top: 14px;">
                            <div class="kk-clip-subbox-row">
                                <span class="kk-sub-label">Telemetry AI &amp; Kualitas</span>
                                <div class="kk-sub-val" style="display:flex;flex-wrap:wrap;gap:8px;align-items:center;">
                                    <span class="badge {{ (isset($mQual['hand_in_frame_ratio']) && (float)$mQual['hand_in_frame_ratio'] < 0.3) ? 'revision_requested' : 'approved' }}">
                                        Tangan di bingkai: {{ $handRatio }}
                                    </span>
                                    <span class="badge {{ $facePii === true ? 'rejected' : 'approved' }}">
                                        Face PII: {{ $facePii === true ? 'Terdeteksi ('.($mQual['face_frames_detected'] ?? 0).' frame)' : ($facePii === false ? 'Aman' : '—') }}
                                    </span>
                                    <span class="badge">Ketajaman (Blur Score): {{ $blurMean }}</span>
                                    @if(isset($mSync['start_offset_ms']))
                                        <span class="badge">Sync Offset: {{ $mSync['start_offset_ms'] }} ms</span>
                                    @endif
                                    @if(isset($mImu['actual_mean_rate_hz']))
                                        <span class="badge">IMU: {{ $mImu['actual_mean_rate_hz'] }} Hz (jitter {{ isset($mImu['jitter_stddev_ns']) ? round(((float)$mImu['jitter_stddev_ns']) / 1000000, 2) : '0' }} ms)</span>
                                    @endif
                                    @if(!empty($mCam['mount']) || !empty($mCam['lens']))
                                        <span class="badge">Kamera: {{ $mCam['mount'] ?? '—' }} · {{ $mCam['lens'] ?? '—' }}</span>
                                    @endif
                                    @if(isset($mCam['fx'], $mCam['fy']))
                                        <span class="badge">Intrinsics: fx={{ $mCam['fx'] }}, fy={{ $mCam['fy'] }} ({{ $mCam['intrinsics_source'] ?? '—' }})</span>
                                    @endif
                                </div>
                            </div>
                            @if($facePii === true)
                                @php
                                    $faceSecs = collect($mQual['face_timestamps_ms'] ?? [])
                                        ->take(10)
                                        ->map(fn ($ms) => round(((float) $ms) / 1000, 1).'s')
                                        ->implode(', ');
                                @endphp
                                <p class="notice failure" style="margin-top: 10px;">
                                    <strong>Peringatan Privasi (Face PII):</strong> Wajah terdeteksi pada {{ $mQual['face_frames_detected'] ?? 0 }} frame{{ $faceSecs !== '' ? ' (detik: '.$faceSecs.')' : '' }}. Pastikan wajah sudah di-blur sebelum video diserahkan ke pembeli atau annotator eksternal.
                                </p>
                            @endif
                        </div>
                    @endif

                    <div class="kk-clip-subbox">
                        @php
                            $videoSha256 = $videoAsset?->sha256
                                ?? (is_array($manifest ?? null) ? ($manifest['integrity']['video_sha256'] ?? null) : null);
                        @endphp
                        @if(is_string($videoSha256) && $videoSha256 !== '')
                            <div class="kk-clip-subbox-row">
                                <span class="kk-sub-label">Video SHA-256</span>
                                <div class="kk-sub-val">
                                    <code style="font-size:12px;word-break:break-all;">{{ $videoSha256 }}</code>
                                </div>
                            </div>
                        @endif
                        @if(isset($manifestVerification))
                            @php
                                $mvStatus = $manifestVerification['status'] ?? 'missing';
                                $mvBadge = $mvStatus === 'verified' ? 'approved' : ($mvStatus === 'invalid' ? 'rejected' : 'pending');
                            @endphp
                            <div class="kk-clip-subbox-row">
                                <span class="kk-sub-label">Sertifikasi &amp; Signature</span>
                                <div class="kk-sub-val" style="display:flex;flex-wrap:wrap;gap:8px;align-items:center;">
                                    <span class="badge {{ $mvBadge }}">{{ $manifestVerification['label'] ?? '—' }}</span>
                                    @if(!empty($manifestVerification['security_level']) && $manifestVerification['security_level'] !== 'UNKNOWN')
                                        <span class="badge">{{ $manifestVerification['security_level'] }}</span>
                                    @endif
                                    @if(!empty($manifestVerification['public_key_fingerprint']))
                                        <span class="muted">Key: <code>{{ $manifestVerification['public_key_fingerprint'] }}</code></span>
                                    @endif
                                    @if($manifestVerification['owner_bound'] === true)
                                        <span class="badge approved">Owner Bound ✓</span>
                                    @elseif($manifestVerification['owner_bound'] === false)
                                        <span class="badge rejected">Owner Mismatch</span>
                                    @endif
                                </div>
                            </div>
                        @endif
                        <div class="kk-clip-subbox-row">
                            <span class="kk-sub-label">Validasi IMU</span>
                            <div class="kk-sub-val">
                                @include('admin.partials.imu', ['imuStatus' => $hasImu ? $revision->imu_status : 'unchecked'])
                                @if($hasImu && $revision->imu_status === 'valid')
                                    <span class="muted">ACCEL &amp; GYRO berurutan per kanal</span>
                                @elseif(!$hasImu)
                                    <span class="muted">Berkas CSV IMU tidak tersedia</span>
                                @endif
                            </div>
                        </div>

                        <div class="kk-clip-subbox-row">
                            <span class="kk-sub-label">Persetujuan</span>
                            <div class="kk-sub-val">
                                @if(count($consents))
                                    <span>{{ count($consents) }} dokumen tersedia</span>
                                    @can('download', $clip)
                                        <div class="kk-consent-pills">
                                            @foreach($consents as $name)
                                                <a class="btn-sm" href="{{ $artifactUrl($name) }}">Unduh Persetujuan {{ $loop->iteration }} ({{ strtoupper(pathinfo($name, PATHINFO_EXTENSION)) }})</a>
                                            @endforeach
                                        </div>
                                    @endcan
                                @elseif(($documents['review']['other_people'] ?? null) === false)
                                    <span class="badge approved">Tidak ada pihak lain dalam rekaman (persetujuan kontributor aktif)</span>
                                @else
                                    <span class="muted">Belum ada dokumen persetujuan pada revisi ini</span>
                                @endif
                            </div>
                        </div>
                    </div>

                    {{-- Technical / Raw Details Collapsed by Default --}}
                    <details class="kk-clip-details">
                        <summary>Detail Teknis &amp; Laporan APK</summary>
                        <div class="kk-tech-meta">
                            <div><span class="muted">ID Klip:</span> <span class="mono">{{ $clip->uuid }}</span></div>
                            <div><span class="muted">Hash Revisi:</span> <span class="mono">{{ $revision->hash }}</span></div>
                        </div>
                        @foreach(['inspection' => 'Inspeksi yang dilaporkan APK', 'review' => 'Peninjauan yang dilaporkan APK'] as $name => $label)
                            <details class="kk-clip-details">
                                <summary>{{ $label }}</summary>
                                @if($documents[$name] !== null)
                                    <pre class="kk-json-pre">{{ json_encode((object) $documents[$name], JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE) }}</pre>
                                    @can('download', $clip)<a class="btn-sm" href="{{ $artifactUrl($name) }}">Unduh JSON</a>@endcan
                                @else
                                    <p class="muted">Berkas laporan APK tidak tersedia.</p>
                                @endif
                            </details>
                        @endforeach
                    </details>
                </div>
            </section>
        </div>

        {{-- Right Column: Sticky 1-Click QC Decision & History --}}
        <aside class="kk-clip-side">
            <section class="panel kk-clip-card kk-qc-sticky">
                <header class="kk-clip-card-head">
                    <div>
                        <h2>Keputusan QC</h2>
                        <p class="muted">Pilih status untuk revisi yang sedang dibuka.</p>
                    </div>
                </header>

                <div class="kk-clip-body">
                    @if(!empty($qcBlockers))
                        <div class="notice failure" style="margin-bottom: 12px;">
                            <strong>Tidak memenuhi syarat Lulus (Approved):</strong>
                            <ul style="margin: 6px 0 0 18px; padding: 0;">
                                @foreach($qcBlockers as $blocker)
                                    <li>{{ $blocker }}</li>
                                @endforeach
                            </ul>
                        </div>
                    @endif
                    @can('review', $clip)
                    <form method="post" class="kk-qc-form" action="{{ route('admin.clips.review', [$clip, $revision->hash]) }}">
                        @csrf
                        <fieldset class="kk-qc-fieldset">
                            <legend class="sr-only">Pilih keputusan QC</legend>
                            <div class="kk-qc-options" role="radiogroup" aria-label="Keputusan QC">
                                <label class="kk-qc-opt is-approved" @if(!empty($qcBlockers)) style="opacity:0.45;pointer-events:none;" title="Klip gagal cek teknis / durasi > 20 menit" @endif>
                                    <input type="radio" name="decision" value="approved" required @disabled(!empty($qcBlockers)) @checked($selectedDecision === 'approved' && empty($qcBlockers))>
                                    <span class="kk-qc-opt-box">
                                        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M20 6L9 17l-5-5"/></svg>
                                        <span>Lulus</span>
                                    </span>
                                </label>
                                <label class="kk-qc-opt is-revision">
                                    <input type="radio" name="decision" value="revision_requested" required @checked($selectedDecision === 'revision_requested')>
                                    <span class="kk-qc-opt-box">
                                        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M1 4v6h6M23 20v-6h-6"/><path d="M20.49 9A9 9 0 005.64 5.64L1 10m22 4l-4.64 4.36A9 9 0 013.51 15"/></svg>
                                        <span>Perlu revisi</span>
                                    </span>
                                </label>
                                <label class="kk-qc-opt is-rejected">
                                    <input type="radio" name="decision" value="rejected" required @checked($selectedDecision === 'rejected')>
                                    <span class="kk-qc-opt-box">
                                        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M18 6L6 18M6 6l12 12"/></svg>
                                        <span>Ditolak</span>
                                    </span>
                                </label>
                            </div>
                            @error('decision')<span class="field-error">{{ $message }}</span>@enderror
                        </fieldset>

                        <div class="kk-field">
                            <label for="reason">Catatan / Alasan</label>
                            <textarea id="reason" name="reason" rows="3" maxlength="2000" placeholder="Tulis catatan QC (wajib untuk Perlu revisi &amp; Ditolak)..." aria-describedby="reason-hint" @error('reason') aria-invalid="true" @enderror>{{ old('reason') }}</textarea>
                            <span class="muted" id="reason-hint" style="font-size:.78rem">Wajib diisi jika memilih Perlu revisi atau Ditolak.</span>
                            @error('reason')<span class="field-error">{{ $message }}</span>@enderror
                        </div>

                        <button class="primary" type="submit" style="width:100%">Simpan Keputusan</button>
                    </form>
                    @endcan

                    <div class="kk-qc-history">
                        <h3>Riwayat Keputusan</h3>
                        @forelse($history as $review)
                            <article class="kk-history-item">
                                <div class="kk-history-head">
                                    <span class="badge {{ $review->decision }}">{{ App\Models\QcReview::LABELS[$review->decision] }}</span>
                                    <span class="muted">{{ $review->created_at->setTimezone('Asia/Makassar')->format('d/m/Y H:i') }} WITA</span>
                                </div>
                                <div class="kk-history-by">{{ $review->reviewer->email }}</div>
                                @if($review->reason)<p class="kk-history-note">{{ $review->reason }}</p>@endif
                            </article>
                        @empty
                            <p class="muted" style="margin:.4rem 0 0;font-size:.86rem">Belum ada keputusan untuk revisi ini.</p>
                        @endforelse
                        {{ $history->links('admin.partials.pagination') }}
                    </div>
                </div>
            </section>
        </aside>
    </div>
</div>

@can('delete', $clip)
<div id="modal-delete-clip" class="kk-modal-backdrop" role="dialog" aria-modal="true" aria-labelledby="modal-delete-clip-title" hidden>
    <div class="kk-modal kk-modal-sm">
        <header class="kk-modal-head">
            <div class="kk-modal-title-wrap">
                <span class="kk-stat-icon is-red" aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M3 6h18M19 6v14a2 2 0 01-2 2H7a2 2 0 01-2-2V6m3 0V4a2 2 0 012-2h4a2 2 0 012 2v2M10 11v6M14 11v6"/></svg>
                </span>
                <div>
                    <h2 id="modal-delete-clip-title">Hapus Rekaman Ini?</h2>
                    <p class="muted">{{ $revision->task_name }} · <span class="mono">{{ substr($clip->uuid, 0, 8) }}</span></p>
                </div>
            </div>
            <button type="button" class="kk-modal-close" data-modal-close aria-label="Tutup">&times;</button>
        </header>
        <form method="post" class="kk-modal-form" action="{{ route('admin.clips.destroy', $clip) }}">
            @csrf
            @method('DELETE')
            <div class="kk-danger-summary">
                Rekaman ini akan dihapus permanen dan tidak dapat dipulihkan dari:
                <ul class="kk-danger-list">
                    <li>Bucket <strong>Cloudflare R2</strong> (file video &amp; sensor IMU)</li>
                    <li>Penyimpanan arsip lokal server</li>
                    <li>Database rekaman beserta riwayat QC</li>
                </ul>
            </div>
            <footer class="kk-modal-foot">
                <button type="button" class="button" data-modal-close>Batal</button>
                <button type="submit" class="button danger-solid" data-loading-text="Menghapus...">Ya, Hapus Permanen</button>
            </footer>
        </form>
    </div>
</div>
@endcan
@endsection
