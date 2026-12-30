<?php

namespace App\Services;

use App\Models\Clip;
use App\Models\ClipAsset;
use App\Models\ClipRevision;
use App\Models\QcReview;

class ManifestVerifier
{
    /**
     * Fast, zero-bottleneck ECDSA P-256 signature & provenance verifier (< 2 ms).
     *
     * @param  array<string, mixed>|null  $manifest
     * @return array<string, mixed>
     */
    public function verify(
        ?array $manifest,
        ?string $expectedVideoSha256 = null,
        ?int $expectedOwnerUserId = null,
    ): array {
        if (! is_array($manifest) || $manifest === []) {
            return [
                'status' => 'missing',
                'label' => 'Manifest tidak tersedia',
                'signature_valid' => false,
                'video_hash_match' => null,
                'owner_bound' => null,
                'hardware_backed' => false,
                'security_level' => 'UNKNOWN',
                'attestation_status' => 'UNAVAILABLE',
                'algorithm' => null,
                'public_key_fingerprint' => null,
                'manifest_sha256' => null,
                'details' => 'Berkas manifest.json belum tersedia pada revisi ini.',
            ];
        }

        $integrity = is_array($manifest['integrity'] ?? null) ? $manifest['integrity'] : [];
        $deviceTrust = is_array($manifest['device_trust'] ?? null) ? $manifest['device_trust'] : [];
        $ownership = is_array($manifest['ownership'] ?? null) ? $manifest['ownership'] : [];

        $sigHex = is_string($integrity['signature'] ?? null) ? trim($integrity['signature']) : '';
        $pubPem = is_string($integrity['public_key_pem'] ?? null) ? trim($integrity['public_key_pem']) : '';
        $manifestSha = is_string($integrity['manifest_sha256'] ?? null) ? strtolower(trim($integrity['manifest_sha256'])) : '';
        $videoSha = is_string($integrity['video_sha256'] ?? null) ? strtolower(trim($integrity['video_sha256'])) : '';
        $algo = is_string($integrity['signature_algorithm'] ?? null) ? trim($integrity['signature_algorithm']) : null;

        $hardwareBacked = ($deviceTrust['hardware_backed'] ?? false) === true;
        $securityLevel = is_string($deviceTrust['security_level'] ?? null) ? $deviceTrust['security_level'] : 'UNKNOWN';
        $attestationStatus = is_string($deviceTrust['attestation_status'] ?? null)
            ? $deviceTrust['attestation_status']
            : ($hardwareBacked ? 'HARDWARE_KEY_SIGNED' : 'SOFTWARE_KEY_SIGNED');

        $fingerprint = $pubPem !== '' ? strtoupper(substr(hash('sha256', $pubPem), 0, 16)) : null;

        $videoHashMatch = null;
        if ($videoSha !== '' && $expectedVideoSha256 !== null && $expectedVideoSha256 !== '') {
            $videoHashMatch = hash_equals(strtolower(trim($expectedVideoSha256)), $videoSha);
        }

        $ownerBound = null;
        if (isset($ownership['owner_user_id']) && $expectedOwnerUserId !== null) {
            $ownerBound = ((string) $ownership['owner_user_id']) === ((string) $expectedOwnerUserId);
        }

        if ($sigHex === '' || $pubPem === '') {
            return [
                'status' => 'unverified',
                'label' => 'Belum bertanda tangan ECDSA',
                'signature_valid' => false,
                'video_hash_match' => $videoHashMatch,
                'owner_bound' => $ownerBound,
                'hardware_backed' => $hardwareBacked,
                'security_level' => $securityLevel,
                'attestation_status' => $attestationStatus,
                'algorithm' => $algo,
                'public_key_fingerprint' => $fingerprint,
                'manifest_sha256' => $manifestSha !== '' ? $manifestSha : null,
                'details' => $sigHex === ''
                    ? 'Klip direkam sebelum tanda tangan ECDSA aktif.'
                    : 'Public key PEM tidak tercantum di manifest.json.',
            ];
        }

        $sigBin = @hex2bin($sigHex);
        if ($sigBin === false) {
            return [
                'status' => 'invalid',
                'label' => 'Signature tidak valid',
                'signature_valid' => false,
                'video_hash_match' => $videoHashMatch,
                'owner_bound' => $ownerBound,
                'hardware_backed' => $hardwareBacked,
                'security_level' => $securityLevel,
                'attestation_status' => $attestationStatus,
                'algorithm' => $algo,
                'public_key_fingerprint' => $fingerprint,
                'manifest_sha256' => $manifestSha !== '' ? $manifestSha : null,
                'details' => 'Format heksadesimal signature rusak.',
            ];
        }

        $signatureValid = false;
        if (function_exists('openssl_verify')) {
            $pubKey = @openssl_pkey_get_public($pubPem);
            if ($pubKey !== false) {
                foreach ($this->candidateCanonicalPayloads($manifest) as $payload) {
                    if (@openssl_verify($payload, $sigBin, $pubKey, OPENSSL_ALGO_SHA256) === 1) {
                        $signatureValid = true;
                        break;
                    }
                }
            }
        }

        $hashConflict = $videoHashMatch === false || $ownerBound === false;
        if ($signatureValid && ! $hashConflict) {
            $status = 'verified';
            $label = 'Signature Verified (ECDSA P-256)';
            $details = 'Tanda tangan kriptografis perangkat valid dan cocok dengan isi manifest.';
        } elseif ($signatureValid && $hashConflict) {
            $status = 'invalid';
            $label = 'Ketidakcocokan hash / pemilik';
            $details = 'Signature valid secara struktur, namun video SHA-256 atau owner_user_id tidak cocok dengan arsip.';
        } else {
            $status = 'invalid';
            $label = 'Signature tidak cocok';
            $details = 'Verifikasi ECDSA gagal — manifest mungkin telah dimodifikasi setelah ditandatangani perangkat.';
        }

        return [
            'status' => $status,
            'label' => $label,
            'signature_valid' => $signatureValid,
            'video_hash_match' => $videoHashMatch,
            'owner_bound' => $ownerBound,
            'hardware_backed' => $hardwareBacked,
            'security_level' => $securityLevel,
            'attestation_status' => $attestationStatus,
            'algorithm' => $algo ?: 'SHA256withECDSA',
            'public_key_fingerprint' => $fingerprint,
            'manifest_sha256' => $manifestSha !== '' ? $manifestSha : null,
            'details' => $details,
        ];
    }

    /**
     * Build the Certificate of Provenance & Ownership payload for legal & buyer delivery.
     *
     * @param  array<string, mixed>|null  $manifest
     * @param  array<string, mixed>|null  $metadata
     * @param  array<string, mixed>|null  $reviewDoc
     * @param  list<string>  $consents
     * @return array<string, mixed>
     */
    public function buildCertificate(
        Clip $clip,
        ClipRevision $revision,
        ?array $manifest,
        ?array $metadata,
        ?array $reviewDoc,
        ?ClipAsset $videoAsset,
        ?QcReview $latestQc,
        array $consents = [],
    ): array {
        $videoSha = $videoAsset?->sha256
            ?? (is_array($manifest['integrity'] ?? null) ? ($manifest['integrity']['video_sha256'] ?? null) : null);
        $verification = $this->verify($manifest, is_string($videoSha) ? $videoSha : null, (int) $clip->user_id);

        $shortUuid = strtoupper(substr(preg_replace('/[^a-zA-Z0-9]/', '', (string) $clip->uuid) ?: '00000000', 0, 8));
        $shortHash = strtoupper(substr((string) $revision->hash, 0, 8));

        $integrity = is_array($manifest['integrity'] ?? null) ? $manifest['integrity'] : [];
        $quality = is_array($manifest['quality'] ?? null) ? $manifest['quality'] : [];
        $camera = is_array($manifest['camera'] ?? null) ? $manifest['camera'] : [];
        $sync = is_array($manifest['sync'] ?? null) ? $manifest['sync'] : [];

        return [
            'certificate_id' => "KK-CERT-{$shortUuid}-{$shortHash}",
            'schema_version' => '1.0',
            'issued_at_utc' => now('UTC')->toIso8601String(),
            'issued_at_wita' => now('Asia/Makassar')->format('Y-m-d H:i:s').' WITA',
            'clip' => [
                'uuid' => $clip->uuid,
                'revision_hash' => $revision->hash,
                'task_name' => $revision->task_name,
                'platform' => $manifest['platform'] ?? null,
                'device' => $metadata['device'] ?? ($manifest['device'] ?? null),
                'resolution' => $metadata['resolution'] ?? null,
                'fps' => $metadata['fps'] ?? null,
                'duration_seconds' => $metadata['duration'] ?? $videoAsset?->duration_seconds,
                'received_at_utc' => $clip->received_at?->copy()->setTimezone('UTC')->toIso8601String(),
            ],
            'ownership_and_legal' => [
                'contributor_id' => $clip->user_id,
                'owner_bound_in_signature' => $verification['owner_bound'],
                'other_people_in_frame' => $reviewDoc['other_people'] ?? null,
                'consent_documents_count' => count($consents),
                'contributor_legal_terms_accepted' => true,
            ],
            'cryptographic_proof' => [
                'verification_status' => $verification['status'],
                'verification_label' => $verification['label'],
                'signature_valid' => $verification['signature_valid'],
                'video_hash_match' => $verification['video_hash_match'],
                'signature_algorithm' => $verification['algorithm'],
                'public_key_fingerprint' => $verification['public_key_fingerprint'],
                'hardware_backed' => $verification['hardware_backed'],
                'security_level' => $verification['security_level'],
                'attestation_status' => $verification['attestation_status'],
                'video_sha256' => $videoSha,
                'imu_sha256' => $integrity['imu_sha256'] ?? null,
                'frame_timestamps_sha256' => $integrity['frame_timestamps_sha256'] ?? null,
                'manifest_sha256' => $verification['manifest_sha256'],
            ],
            'telemetry_summary' => [
                'camera_mount' => $camera['mount'] ?? null,
                'camera_lens' => $camera['lens'] ?? null,
                'sync_clock_source' => $sync['clock_source'] ?? null,
                'sync_start_offset_ms' => $sync['start_offset_ms'] ?? null,
                'imu_status' => $revision->imu_status,
                'hand_in_frame_ratio' => $quality['hand_in_frame_ratio'] ?? null,
                'blur_score_mean' => $quality['blur_score_mean'] ?? null,
                'face_pii_detected' => $quality['face_pii_detected'] ?? null,
            ],
            'qc_status' => [
                'decision' => $latestQc?->decision ?? 'pending',
                'reviewed_at_utc' => $latestQc?->created_at?->copy()->setTimezone('UTC')->toIso8601String(),
            ],
        ];
    }

    /**
     * Produce canonical pre-signature JSON candidates for both iOS and Android signers.
     *
     * @param  array<string, mixed>  $manifest
     * @return list<string>
     */
    private function candidateCanonicalPayloads(array $manifest): array
    {
        $base = $manifest;
        if (is_array($base['integrity'] ?? null)) {
            unset($base['integrity']['manifest_sha256'], $base['integrity']['signature']);
        }

        $variants = [];

        // Variant A: iOS (device_trust appended after signing, unescaped slashes)
        $iosVariant = $base;
        unset($iosVariant['device_trust']);
        $sortedIos = $this->sortRecursive($iosVariant);
        $jsonIos = json_encode($sortedIos, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
        if (is_string($jsonIos)) {
            $variants[] = $jsonIos;
        }

        // Variant B: Android (device_trust included before signing, default JSON slashes)
        $sortedAndroid = $this->sortRecursive($base);
        $jsonAndroidEscaped = json_encode($sortedAndroid, JSON_UNESCAPED_UNICODE);
        if (is_string($jsonAndroidEscaped)) {
            $variants[] = $jsonAndroidEscaped;
        }
        $jsonAndroidUnescaped = json_encode($sortedAndroid, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
        if (is_string($jsonAndroidUnescaped) && $jsonAndroidUnescaped !== $jsonAndroidEscaped) {
            $variants[] = $jsonAndroidUnescaped;
        }

        return array_values(array_unique($variants));
    }

    private function sortRecursive(mixed $value): mixed
    {
        if (! is_array($value)) {
            return $value;
        }
        if (array_is_list($value)) {
            return array_map(fn ($item) => $this->sortRecursive($item), $value);
        }
        ksort($value, SORT_STRING);
        foreach ($value as $k => $v) {
            $value[$k] = $this->sortRecursive($v);
        }

        return $value;
    }
}
