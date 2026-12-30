<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Certificate of Provenance &amp; Ownership — {{ $certificate['certificate_id'] }}</title>
    <style>
        body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; background: #f8fafc; color: #0f172a; margin: 0; padding: 28px; }
        .sheet { max-width: 820px; margin: 0 auto; background: #fff; border: 1px solid #cbd5e1; border-radius: 16px; padding: 36px; box-shadow: 0 12px 32px rgba(15,23,42,0.06); }
        .head { display: flex; justify-content: space-between; align-items: flex-start; border-bottom: 2px solid #0f172a; padding-bottom: 18px; margin-bottom: 22px; gap: 16px; }
        .brand { font-size: 13px; font-weight: 800; letter-spacing: 1.4px; text-transform: uppercase; color: #0284c7; }
        h1 { margin: 6px 0 4px; font-size: 24px; }
        .muted { color: #64748b; font-size: 13px; }
        .badge { display: inline-block; padding: 5px 12px; border-radius: 999px; font-size: 12px; font-weight: 700; }
        .verified { background: #dcfce7; color: #166534; }
        .unverified { background: #fef3c7; color: #92400e; }
        .invalid { background: #fee2e2; color: #991b1b; }
        h2 { font-size: 14px; text-transform: uppercase; letter-spacing: 0.8px; color: #334155; margin: 22px 0 10px; border-bottom: 1px solid #e2e8f0; padding-bottom: 6px; }
        table { width: 100%; border-collapse: collapse; font-size: 13.5px; }
        th, td { text-align: left; padding: 8px 6px; border-bottom: 1px solid #f1f5f9; vertical-align: top; }
        th { width: 34%; color: #475569; font-weight: 600; }
        code { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; font-size: 12px; word-break: break-all; background: #f1f5f9; padding: 2px 6px; border-radius: 6px; }
        .toolbar { max-width: 820px; margin: 0 auto 14px; display: flex; justify-content: flex-end; gap: 10px; }
        .btn { display: inline-flex; align-items: center; padding: 9px 14px; border-radius: 10px; font-size: 13px; font-weight: 700; text-decoration: none; cursor: pointer; border: 1px solid #cbd5e1; background: #fff; color: #0f172a; }
        .btn-primary { background: #0284c7; border-color: #0284c7; color: #fff; }
        @media print {
            body { background: #fff; padding: 0; }
            .toolbar { display: none; }
            .sheet { box-shadow: none; border: none; padding: 0; }
        }
    </style>
</head>
<body>
    <div class="toolbar">
        <a class="btn" href="{{ route('admin.clips.certificate', [$clip, $revision->hash, 'format' => 'json']) }}">Unduh JSON</a>
        <button class="btn btn-primary" onclick="window.print()">Cetak / Simpan PDF</button>
    </div>

    <div class="sheet">
        <div class="head">
            <div>
                <div class="brand">KameraKita AI · Provenance &amp; Ownership</div>
                <h1>Certificate of Authenticity &amp; Ownership</h1>
                <div class="muted">Certificate ID: <strong>{{ $certificate['certificate_id'] }}</strong> · Issued {{ $certificate['issued_at_wita'] }}</div>
            </div>
            @php
                $vStatus = $certificate['cryptographic_proof']['verification_status'] ?? 'unverified';
                $badgeClass = $vStatus === 'verified' ? 'verified' : ($vStatus === 'invalid' ? 'invalid' : 'unverified');
            @endphp
            <span class="badge {{ $badgeClass }}">{{ $certificate['cryptographic_proof']['verification_label'] ?? 'Unverified' }}</span>
        </div>

        <h2>1. Clip Identification</h2>
        <table>
            <tr><th>Clip UUID</th><td><code>{{ $certificate['clip']['uuid'] }}</code></td></tr>
            <tr><th>Revision Hash</th><td><code>{{ $certificate['clip']['revision_hash'] }}</code></td></tr>
            <tr><th>Task Name</th><td>{{ $certificate['clip']['task_name'] }}</td></tr>
            <tr><th>Capture Device / Platform</th><td>{{ $certificate['clip']['device'] ?? '—' }} ({{ strtoupper((string) ($certificate['clip']['platform'] ?? '—')) }})</td></tr>
            <tr><th>Video Spec</th><td>{{ $certificate['clip']['resolution'] ?? '—' }} · {{ $certificate['clip']['fps'] ?? '—' }} FPS · {{ $certificate['clip']['duration_seconds'] ?? '—' }}s</td></tr>
            <tr><th>Received (UTC)</th><td>{{ $certificate['clip']['received_at_utc'] ?? '—' }}</td></tr>
        </table>

        <h2>2. Cryptographic Integrity Proof</h2>
        <table>
            <tr><th>ECDSA Signature Status</th><td><strong>{{ $certificate['cryptographic_proof']['verification_label'] }}</strong></td></tr>
            <tr><th>Signature Algorithm</th><td><code>{{ $certificate['cryptographic_proof']['signature_algorithm'] ?? '—' }}</code></td></tr>
            <tr><th>Device Hardware Security</th><td>{{ $certificate['cryptographic_proof']['hardware_backed'] ? 'Hardware-Backed' : 'Software/Keychain' }} · {{ $certificate['cryptographic_proof']['security_level'] }} ({{ $certificate['cryptographic_proof']['attestation_status'] }})</td></tr>
            <tr><th>Public Key Fingerprint</th><td><code>{{ $certificate['cryptographic_proof']['public_key_fingerprint'] ?? '—' }}</code></td></tr>
            <tr><th>Video SHA-256</th><td><code>{{ $certificate['cryptographic_proof']['video_sha256'] ?? '—' }}</code></td></tr>
            <tr><th>IMU CSV SHA-256</th><td><code>{{ $certificate['cryptographic_proof']['imu_sha256'] ?? '—' }}</code></td></tr>
            <tr><th>Frame Timestamps SHA-256</th><td><code>{{ $certificate['cryptographic_proof']['frame_timestamps_sha256'] ?? '—' }}</code></td></tr>
            <tr><th>Manifest SHA-256</th><td><code>{{ $certificate['cryptographic_proof']['manifest_sha256'] ?? '—' }}</code></td></tr>
        </table>

        <h2>3. Ownership, Legal Consent &amp; QC</h2>
        <table>
            <tr><th>Contributor Account ID</th><td>#{{ $certificate['ownership_and_legal']['contributor_id'] }} (Verified via Email OTP)</td></tr>
            <tr><th>Owner Bound in Hardware Signature</th><td>{{ $certificate['ownership_and_legal']['owner_bound_in_signature'] === true ? 'Yes (Verified Match)' : ($certificate['ownership_and_legal']['owner_bound_in_signature'] === false ? 'Mismatch' : 'Legacy Clip (Not Embedded)') }}</td></tr>
            <tr><th>Contributor Terms &amp; Data Consent</th><td>Active</td></tr>
            <tr><th>Participant Consent Documents</th><td>{{ $certificate['ownership_and_legal']['consent_documents_count'] }} file(s) attached</td></tr>
            <tr><th>Face PII Detected</th><td>{{ $certificate['telemetry_summary']['face_pii_detected'] === true ? 'Yes (Requires Blur Before External Delivery)' : ($certificate['telemetry_summary']['face_pii_detected'] === false ? 'No (Clear)' : '—') }}</td></tr>
            <tr><th>Internal QC Decision</th><td><strong>{{ strtoupper((string) ($certificate['qc_status']['decision'] ?? 'pending')) }}</strong></td></tr>
        </table>
    </div>
</body>
</html>
