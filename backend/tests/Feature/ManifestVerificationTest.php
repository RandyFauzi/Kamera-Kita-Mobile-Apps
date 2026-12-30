<?php

namespace Tests\Feature;

use App\Services\ManifestVerifier;
use Tests\TestCase;

class ManifestVerificationTest extends TestCase
{
    public function test_manifest_verifier_handles_missing_unverified_and_invalid_signatures(): void
    {
        $verifier = new ManifestVerifier;

        $missing = $verifier->verify(null);
        $this->assertSame('missing', $missing['status']);
        $this->assertFalse($missing['signature_valid']);

        $unverified = $verifier->verify([
            'schema_version' => '3.3',
            'platform' => 'ios',
            'integrity' => [
                'video_sha256' => str_repeat('a', 64),
            ],
            'ownership' => [
                'owner_user_id' => '7',
            ],
        ], str_repeat('a', 64), 7);
        $this->assertSame('unverified', $unverified['status']);
        $this->assertTrue($unverified['video_hash_match']);
        $this->assertTrue($unverified['owner_bound']);

        $badHex = $verifier->verify([
            'schema_version' => '3.3',
            'integrity' => [
                'signature' => 'not-valid-hex!!',
                'public_key_pem' => "-----BEGIN PUBLIC KEY-----\nMFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEtest\n-----END PUBLIC KEY-----",
                'video_sha256' => str_repeat('b', 64),
            ],
        ], str_repeat('b', 64), 7);
        $this->assertSame('invalid', $badHex['status']);
        $this->assertFalse($badHex['signature_valid']);
    }
}
