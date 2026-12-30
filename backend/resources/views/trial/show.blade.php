@extends('trial.layout')
@section('title', 'Sample Details · '.$revision->task_name)
@section('content')
@php
    $artifactUrl = fn (string $artifact): string => route('trial.artifact', [$clip->uuid, $artifact]);
    $mSync = is_array($manifest['sync'] ?? null) ? $manifest['sync'] : [];
    $mCam = is_array($manifest['camera'] ?? null) ? $manifest['camera'] : [];
    $mImu = is_array($manifest['imu'] ?? null) ? $manifest['imu'] : [];
    $mQual = is_array($manifest['quality'] ?? null) ? $manifest['quality'] : [];
    $handRatio = isset($mQual['hand_in_frame_ratio']) ? round(((float) $mQual['hand_in_frame_ratio']) * 100, 1).'%' : '—';
    $facePii = $mQual['face_pii_detected'] ?? null;
    $blurMean = isset($mQual['blur_score_mean']) ? number_format((float) $mQual['blur_score_mean'], 1) : '—';
    $imuKey = $hasImu ? ($revision->imu_status ?? 'unchecked') : 'unchecked';
    $imuLabels = ['valid' => 'Valid', 'invalid' => 'Invalid', 'unchecked' => 'Unchecked'];
    $imuClasses = ['valid' => 'approved', 'invalid' => 'rejected', 'unchecked' => 'pending'];
@endphp

<div class="kk-dashboard">
    <div class="kk-clip-top">
        <a class="kk-back-pill" href="{{ route('trial.index') }}">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M19 12H5M12 19l-7-7 7-7"/></svg>
            <span>Back to Trial Catalog</span>
        </a>
    </div>

    <header class="panel kk-clip-hero">
        <div class="kk-clip-hero-main">
            <div class="kk-clip-title-row">
                <h1>{{ $revision->task_name }}</h1>
                <span class="badge approved">QC Approved</span>
                <span class="badge">{{ $revision->narrated ? 'Narrated' : 'Original' }}</span>
            </div>
            <div class="kk-clip-submeta">
                <span class="mono">ID {{ substr($clip->uuid, 0, 8) }}</span>
                <span aria-hidden="true">·</span>
                <span>{{ $clip->received_at->setTimezone('Asia/Makassar')->format('Y-m-d H:i') }} UTC+8</span>
                <span aria-hidden="true">·</span>
                <span>IMU: <span class="badge {{ $imuClasses[$imuKey] ?? 'pending' }}">{{ $imuLabels[$imuKey] ?? 'Unchecked' }}</span></span>
            </div>
        </div>
        <div class="actions">
            <a class="button primary" href="{{ route('trial.bundle', $clip->uuid) }}">
                <svg class="btn-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 15v4a2 2 0 01-2 2H5a2 2 0 01-2-2v-4M7 10l5 5 5-5M12 15V3"/></svg>
                <span>Download ZIP Package</span>
            </a>
        </div>
    </header>

    <div class="kk-clip-layout">
        {{-- Left Column: Video Player, Downloads & Metadata --}}
        <div class="kk-clip-main">
            <section class="panel kk-clip-card">
                <header class="kk-clip-card-head">
                    <div>
                        <h2>Video Preview</h2>
                        <p class="muted">{{ $revision->narrated ? 'Sample recording with voice narration (MP4)' : 'Original egocentric video recording (MP4)' }}</p>
                    </div>
                    <span class="badge">Read-Only Stream</span>
                </header>

                <div class="kk-clip-body">
                    @if($hasSelectedVideo)
                        <video class="video" aria-label="{{ $revision->narrated ? 'Narrated video' : 'Original video' }}" controls preload="metadata" playsinline src="{{ $artifactUrl($revision->narrated ? 'narration' : 'original') }}"></video>
                    @else
                        <p class="notice failure">Sample video is not yet available in the archive.</p>
                    @endif

                    <div class="kk-clip-actions-bar">
                        @if($hasSelectedVideo)
                            <a class="btn-sm" href="{{ $artifactUrl($revision->narrated ? 'narration' : 'original') }}?download=1" download="{{ $fileStem }}{{ $revision->narrated ? '_narrated.mp4' : '.mp4' }}">Download {{ $revision->narrated ? 'Narrated MP4' : 'MP4 Video' }}</a>
                        @endif
                        @if($revision->narrated && $hasOriginal)
                            <a class="btn-sm" href="{{ $artifactUrl('original') }}?download=1" download="{{ $fileStem }}.mp4">Download Original MP4</a>
                        @endif
                        @if($hasImu)
                            <a class="btn-sm" href="{{ $artifactUrl('imu') }}?download=1" download="{{ $fileStem }}_imu.csv">Download IMU CSV</a>
                        @endif
                        @if($hasFrameTimestamps)
                            <a class="btn-sm" href="{{ $artifactUrl('frame_timestamps') }}?download=1" download="{{ $fileStem }}_frame_timestamps.csv">Frame Timestamps CSV</a>
                        @endif
                        @if($documents['metadata'] !== null)
                            <a class="btn-sm" href="{{ $artifactUrl('metadata') }}?download=1" download="{{ $fileStem }}_metadata.json">Metadata JSON</a>
                        @endif
                        @if($hasManifest)
                            <a class="btn-sm" href="{{ $artifactUrl('manifest') }}?download=1" download="{{ $fileStem }}_manifest.json">Manifest JSON</a>
                        @endif
                    </div>
                </div>
            </section>

            <section class="panel kk-clip-card">
                <header class="kk-clip-card-head">
                    <div>
                        <h2>Specifications &amp; Telemetry Output</h2>
                        <p class="muted">Device capture metadata, IMU sensor synchronization, and AI quality metrics.</p>
                    </div>
                </header>

                <div class="kk-clip-body">
                    @if($documents['metadata'] !== null)
                        <dl class="kk-meta-grid">
                        @foreach(['category' => 'Category', 'workplace_type' => 'Workplace Type', 'country' => 'Country', 'recorder_role' => 'Recorder Role', 'device' => 'Device', 'duration' => 'Duration (sec)', 'resolution' => 'Resolution', 'fps' => 'FPS'] as $field => $label)
                            <div class="kk-meta-item">
                                <dt>{{ $label }}</dt>
                                <dd>{{ is_scalar($documents['metadata'][$field] ?? null) ? $documents['metadata'][$field] : '—' }}</dd>
                            </div>
                        @endforeach
                        </dl>
                    @else
                        <p class="muted">Metadata is not available for this sample.</p>
                    @endif

                    @if(is_array($manifest))
                        <div class="kk-clip-subbox">
                            <div class="kk-clip-subbox-row">
                                <span class="kk-sub-label">AI Telemetry &amp; Quality</span>
                                <div class="kk-sub-val">
                                    <span class="badge {{ (isset($mQual['hand_in_frame_ratio']) && (float)$mQual['hand_in_frame_ratio'] < 0.3) ? 'revision_requested' : 'approved' }}">
                                        Hands in Frame: {{ $handRatio }}
                                    </span>
                                    <span class="badge {{ $facePii === true ? 'rejected' : 'approved' }}">
                                        Face PII: {{ $facePii === true ? 'Detected ('.($mQual['face_frames_detected'] ?? 0).' frames)' : ($facePii === false ? 'Clear' : '—') }}
                                    </span>
                                    <span class="badge">Sharpness (Blur Score): {{ $blurMean }}</span>
                                    @if(isset($mSync['start_offset_ms']))
                                        <span class="badge">Sync Offset: {{ $mSync['start_offset_ms'] }} ms</span>
                                    @endif
                                    @if(isset($mImu['actual_mean_rate_hz']))
                                        <span class="badge">IMU: {{ $mImu['actual_mean_rate_hz'] }} Hz</span>
                                    @endif
                                    @if(isset($manifestVerification) && ($manifestVerification['status'] ?? '') === 'verified')
                                        <span class="badge approved">ECDSA Signature Verified ✓</span>
                                    @endif
                                    @if(!empty($mCam['mount']) || !empty($mCam['lens']))
                                        <span class="badge">Camera: {{ $mCam['mount'] ?? '—' }} · {{ $mCam['lens'] ?? '—' }}</span>
                                    @endif
                                    @if(isset($mCam['fx'], $mCam['fy']))
                                        <span class="badge">Intrinsics: fx={{ $mCam['fx'] }}, fy={{ $mCam['fy'] }}</span>
                                    @endif
                                </div>
                            </div>
                        </div>
                    @endif
                </div>
            </section>
        </div>

        {{-- Right Column: Dataset Package Summary & Raw JSON Inspector --}}
        <aside class="kk-clip-side">
            <section class="panel kk-clip-card kk-qc-sticky">
                <header class="kk-clip-card-head">
                    <div>
                        <h2>JSON Output Inspector</h2>
                        <p class="muted">Raw structured telemetry ready for AI training pipelines.</p>
                    </div>
                </header>

                <div class="kk-clip-body">
                    <div class="kk-tech-meta" style="padding:0">
                        <div><span class="muted">Clip UUID:</span> <span class="mono">{{ $clip->uuid }}</span></div>
                        <div><span class="muted">Schema:</span> <span class="mono">{{ $manifest['schema_version'] ?? 'standard' }}</span></div>
                        <div><span class="muted">Privacy:</span> <span>Anonymized (PII &amp; personal consents excluded)</span></div>
                    </div>

                    @if(is_array($manifest))
                        <details class="kk-clip-details" open>
                            <summary>manifest.json (Telemetry &amp; Quality)</summary>
                            <pre class="kk-json-pre">{{ json_encode((object) $manifest, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE) }}</pre>
                        </details>
                    @endif

                    @if($documents['metadata'] !== null)
                        <details class="kk-clip-details">
                            <summary>metadata.json</summary>
                            <pre class="kk-json-pre">{{ json_encode((object) $documents['metadata'], JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE) }}</pre>
                        </details>
                    @endif

                    @if($documents['inspection'] !== null)
                        <details class="kk-clip-details">
                            <summary>inspection.json (Codec &amp; FPS)</summary>
                            <pre class="kk-json-pre">{{ json_encode((object) $documents['inspection'], JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE) }}</pre>
                        </details>
                    @endif
                </div>
            </section>
        </aside>
    </div>
</div>
@endsection
