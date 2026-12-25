<?php

namespace App\Services;

use Illuminate\Support\Facades\Http;
use RuntimeException;

/**
 * Lightweight AWS Signature V4 client for Cloudflare R2 (S3-compatible)
 * requiring zero external Composer packages on shared hosting.
 */
class R2StorageService
{
    private string $key;
    private string $secret;
    private string $bucket;
    private string $endpoint;
    private string $region;

    public function __construct()
    {
        $config = config('filesystems.disks.r2', []);
        $this->key = (string) ($config['key'] ?? '');
        $this->secret = (string) ($config['secret'] ?? '');
        $this->bucket = (string) ($config['bucket'] ?? '');
        $this->endpoint = rtrim((string) ($config['endpoint'] ?? ''), '/');
        $this->region = (string) ($config['region'] ?? 'auto');
    }

    public function isConfigured(): bool
    {
        return $this->key !== ''
            && $this->secret !== ''
            && $this->bucket !== ''
            && $this->endpoint !== '';
    }

    public function createMultipartUpload(string $objectKey, string $contentType = 'video/mp4'): string
    {
        $url = $this->objectUrl($objectKey).'?uploads=';
        $headers = $this->signRequest('POST', $this->objectPath($objectKey), ['uploads' => ''], '');
        $headers['Content-Type'] = $contentType;

        $response = Http::withHeaders($headers)->send('POST', $url);
        if (! $response->successful()) {
            throw new RuntimeException('R2 createMultipartUpload failed: '.$response->status().' '.$response->body());
        }

        $xml = @simplexml_load_string($response->body());
        $uploadId = $xml && isset($xml->UploadId) ? (string) $xml->UploadId : '';
        if ($uploadId === '') {
            throw new RuntimeException('R2 response missing UploadId.');
        }

        return $uploadId;
    }

    public function presignUploadPart(
        string $objectKey,
        string $uploadId,
        int $partNumber,
        int $expiresSeconds = 900,
    ): string {
        return $this->presignUrl('PUT', $this->objectPath($objectKey), [
            'partNumber' => (string) $partNumber,
            'uploadId' => $uploadId,
        ], $expiresSeconds);
    }

    /**
     * @param  array<int, array{part:int, etag:string}>  $parts
     */
    public function completeMultipartUpload(string $objectKey, string $uploadId, array $parts): void
    {
        usort($parts, fn (array $a, array $b): int => $a['part'] <=> $b['part']);

        $xmlParts = '';
        foreach ($parts as $part) {
            $etag = htmlspecialchars(trim($part['etag'], '"'), ENT_XML1);
            $num = (int) $part['part'];
            $xmlParts .= "<Part><PartNumber>{$num}</PartNumber><ETag>\"{$etag}\"</ETag></Part>";
        }
        $body = "<CompleteMultipartUpload>{$xmlParts}</CompleteMultipartUpload>";

        $query = ['uploadId' => $uploadId];
        $url = $this->objectUrl($objectKey).'?uploadId='.rawurlencode($uploadId);
        $headers = $this->signRequest('POST', $this->objectPath($objectKey), $query, $body);

        $response = Http::withHeaders($headers)->withBody($body, 'application/xml')->post($url);
        if (! $response->successful()) {
            throw new RuntimeException('R2 completeMultipartUpload failed: '.$response->status().' '.$response->body());
        }
    }

    public function abortMultipartUpload(string $objectKey, string $uploadId): void
    {
        $query = ['uploadId' => $uploadId];
        $url = $this->objectUrl($objectKey).'?uploadId='.rawurlencode($uploadId);
        $headers = $this->signRequest('DELETE', $this->objectPath($objectKey), $query, '');
        Http::withHeaders($headers)->delete($url);
    }

    public function presignGetObject(string $objectKey, int $expiresSeconds = 900, ?string $downloadFilename = null): string
    {
        $query = [];
        if ($downloadFilename !== null && $downloadFilename !== '') {
            $safe = preg_replace('/[^a-zA-Z0-9._-]/', '_', $downloadFilename) ?: 'download';
            $query['response-content-disposition'] = "attachment; filename=\"{$safe}\"";
        }

        return $this->presignUrl('GET', $this->objectPath($objectKey), $query, $expiresSeconds);
    }

    public function putObject(string $objectKey, string $contents, string $contentType = 'application/octet-stream'): void
    {
        $url = $this->objectUrl($objectKey);
        $headers = $this->signRequest('PUT', $this->objectPath($objectKey), [], $contents);

        $response = Http::withHeaders($headers)->withBody($contents, $contentType)->put($url);
        if (! $response->successful()) {
            throw new RuntimeException('R2 putObject failed: '.$response->status().' '.$response->body());
        }
    }

    public function deleteObject(string $objectKey): bool
    {
        $url = $this->objectUrl($objectKey);
        $headers = $this->signRequest('DELETE', $this->objectPath($objectKey), [], '');

        $response = Http::withHeaders($headers)->delete($url);

        return $response->successful() || $response->status() === 404;
    }

    private function objectPath(string $objectKey): string
    {
        $cleanKey = ltrim($objectKey, '/');
        $segments = array_map('rawurlencode', explode('/', $cleanKey));

        return '/'.rawurlencode($this->bucket).'/'.implode('/', $segments);
    }

    private function objectUrl(string $objectKey): string
    {
        return $this->endpoint.$this->objectPath($objectKey);
    }

    private function hostHeader(): string
    {
        $parsed = parse_url($this->endpoint);
        $host = $parsed['host'] ?? '';
        $port = isset($parsed['port']) ? ':'.$parsed['port'] : '';

        return $host.$port;
    }

    /**
     * @param  array<string, string>  $query
     * @param  array<string, string>  $extraHeaders
     * @return array<string, string>
     */
    private function signRequest(
        string $method,
        string $canonicalUri,
        array $query,
        string $payload,
        array $extraHeaders = [],
    ): array {
        $amzDate = gmdate('Ymd\THis\Z');
        $dateStamp = gmdate('Ymd');
        $payloadHash = hash('sha256', $payload);

        $headers = array_change_key_case($extraHeaders, CASE_LOWER);
        $headers['host'] = $this->hostHeader();
        $headers['x-amz-content-sha256'] = $payloadHash;
        $headers['x-amz-date'] = $amzDate;
        ksort($headers);

        $canonicalHeaders = '';
        foreach ($headers as $k => $v) {
            $canonicalHeaders .= $k.':'.trim($v)."\n";
        }
        $signedHeaders = implode(';', array_keys($headers));
        $canonicalQuery = $this->buildCanonicalQuery($query);

        $canonicalRequest = implode("\n", [
            strtoupper($method),
            $canonicalUri,
            $canonicalQuery,
            $canonicalHeaders,
            $signedHeaders,
            $payloadHash,
        ]);

        $scope = "{$dateStamp}/{$this->region}/s3/aws4_request";
        $stringToSign = implode("\n", [
            'AWS4-HMAC-SHA256',
            $amzDate,
            $scope,
            hash('sha256', $canonicalRequest),
        ]);

        $signingKey = $this->deriveSigningKey($dateStamp);
        $signature = hash_hmac('sha256', $stringToSign, $signingKey);

        $headers['Authorization'] = "AWS4-HMAC-SHA256 Credential={$this->key}/{$scope}, SignedHeaders={$signedHeaders}, Signature={$signature}";

        return $headers;
    }

    /**
     * @param  array<string, string>  $query
     */
    private function presignUrl(string $method, string $canonicalUri, array $query, int $expiresSeconds): string
    {
        $amzDate = gmdate('Ymd\THis\Z');
        $dateStamp = gmdate('Ymd');
        $scope = "{$dateStamp}/{$this->region}/s3/aws4_request";
        $host = $this->hostHeader();

        $allQuery = array_merge($query, [
            'X-Amz-Algorithm' => 'AWS4-HMAC-SHA256',
            'X-Amz-Credential' => "{$this->key}/{$scope}",
            'X-Amz-Date' => $amzDate,
            'X-Amz-Expires' => (string) $expiresSeconds,
            'X-Amz-SignedHeaders' => 'host',
        ]);
        $canonicalQuery = $this->buildCanonicalQuery($allQuery);

        $canonicalRequest = implode("\n", [
            strtoupper($method),
            $canonicalUri,
            $canonicalQuery,
            "host:{$host}\n",
            'host',
            'UNSIGNED-PAYLOAD',
        ]);

        $stringToSign = implode("\n", [
            'AWS4-HMAC-SHA256',
            $amzDate,
            $scope,
            hash('sha256', $canonicalRequest),
        ]);

        $signature = hash_hmac('sha256', $stringToSign, $this->deriveSigningKey($dateStamp));

        return $this->endpoint.$canonicalUri.'?'.$canonicalQuery.'&X-Amz-Signature='.$signature;
    }

    /**
     * @param  array<string, string>  $query
     */
    private function buildCanonicalQuery(array $query): string
    {
        ksort($query);
        $pairs = [];
        foreach ($query as $k => $v) {
            $pairs[] = rawurlencode((string) $k).'='.rawurlencode((string) $v);
        }

        return implode('&', $pairs);
    }

    private function deriveSigningKey(string $dateStamp): string
    {
        $kDate = hash_hmac('sha256', $dateStamp, 'AWS4'.$this->secret, true);
        $kRegion = hash_hmac('sha256', $this->region, $kDate, true);
        $kService = hash_hmac('sha256', 's3', $kRegion, true);

        return hash_hmac('sha256', 'aws4_request', $kService, true);
    }
}
