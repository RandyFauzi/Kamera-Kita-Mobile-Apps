<?php

namespace App\Http\Controllers;

use App\Models\SkilledTradeTask;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

class PublicAgentController extends Controller
{
    public function home(Request $request): Response
    {
        $taskCount = SkilledTradeTask::query()->where('active', true)->count();
        $markdown = $this->homeMarkdown($taskCount);

        if ($this->wantsMarkdown($request)) {
            return $this->markdownResponse($markdown);
        }

        return response()
            ->view('public.home', ['taskCount' => $taskCount])
            ->withHeaders($this->agentHeaders());
    }

    public function about(Request $request): Response
    {
        $title = 'Tentang KameraKita Mobile';
        $description = 'Panduan perekaman video dan sensor gerak untuk tugas Household dan Industrial dengan standar terverifikasi.';
        $body = [
            'KameraKita Mobile menghubungkan aplikasi perekaman di perangkat Android dengan portal peninjauan berbasis web untuk mengumpulkan video aktivitas kerja dan data sensor gerak yang konsisten.',
            'Setiap rekaman dilengkapi pemeriksaan kualitas otomatis dan penyimpanan terenkripsi sebelum ditinjau oleh tim peninjau berwenang.',
        ];

        if ($this->wantsMarkdown($request)) {
            $md = "# {$title}\n\n{$description}\n\n".implode("\n\n", $body)."\n";

            return $this->markdownResponse($md);
        }

        $taskCount = SkilledTradeTask::query()->where('active', true)->count();

        return response()
            ->view('public.about', [
                'path' => '/about',
                'title' => $title,
                'description' => $description,
                'taskCount' => $taskCount,
            ])
            ->withHeaders($this->agentHeaders());
    }

    public function sitemap(): Response
    {
        $urls = [
            ['loc' => url('/'), 'priority' => '1.0'],
            ['loc' => url('/about'), 'priority' => '0.8'],
            ['loc' => url('/llms.txt'), 'priority' => '0.7'],
        ];

        $xml = view('public.sitemap', compact('urls'))->render();

        return response($xml, 200, [
            'Content-Type' => 'application/xml; charset=utf-8',
        ]);
    }

    public function llmsTxt(): Response
    {
        $base = rtrim(url('/'), '/');
        $content = <<<MD
# KameraKita Mobile

> Platform pengumpulan data video egosentris 1080p dan sensor IMU (Accelerometer + Gyroscope) terverifikasi perangkat untuk tugas Household dan Industrial.

## Halaman Utama
- [Beranda]({$base}/): Ringkasan platform, katalog tugas, dan metadata terstruktur.
- [Tentang Kami]({$base}/about): Penjelasan arsitektur capture, validasi IMU, dan alur QC.

## Endpoint Agen & API Publik
- [Katalog Tugas Mobile (JSON)]({$base}/api/mobile/skilled-trade/tasks): Daftar tugas aktif (`?domain=household` atau `?domain=industrial`).
- [MCP Server Card]({$base}/.well-known/mcp/server-card.json): Deskripsi kapabilitas MCP (SEP-1649).
- [Sitemap XML]({$base}/sitemap.xml): Daftar URL terindeks.
MD;

        return response($content."\n", 200, [
            'Content-Type' => 'text/markdown; charset=utf-8',
            'X-Robots-Tag' => 'index, follow',
        ]);
    }

    public function serverCard(): JsonResponse
    {
        $base = rtrim(url('/'), '/');

        return response()->json([
            'name' => 'kamerakita-mobile',
            'version' => '1.0.0',
            'description' => 'KameraKita Mobile skilled-trade and household video + IMU capture catalog.',
            'endpoint' => "{$base}/api/mobile/skilled-trade/tasks",
            'serverInfo' => [
                'name' => 'kamerakita-mobile',
                'version' => '1.0.0',
            ],
            'capabilities' => [
                'tools' => [
                    'listChanged' => false,
                ],
                'resources' => [
                    'subscribe' => false,
                    'listChanged' => false,
                ],
            ],
            'tools' => [
                [
                    'name' => 'list_mobile_tasks',
                    'description' => 'List active KameraKita Mobile recording tasks filtered by domain (household or industrial).',
                    'inputSchema' => [
                        'type' => 'object',
                        'properties' => [
                            'domain' => [
                                'type' => 'string',
                                'enum' => ['household', 'industrial'],
                            ],
                        ],
                    ],
                ],
            ],
        ]);
    }

    private function wantsMarkdown(Request $request): bool
    {
        $accept = strtolower($request->header('Accept', ''));

        return str_contains($accept, 'text/markdown');
    }

    private function markdownResponse(string $markdown): Response
    {
        return response($markdown, 200, $this->agentHeaders() + [
            'Content-Type' => 'text/markdown; charset=utf-8',
        ]);
    }

    private function agentHeaders(): array
    {
        return [
            'Vary' => 'Accept',
            'Link' => '</llms.txt>; rel="alternate"; type="text/markdown", </sitemap.xml>; rel="sitemap"; type="application/xml", </.well-known/mcp/server-card.json>; rel="describedby"; type="application/json"',
        ];
    }

    private function homeMarkdown(int $taskCount): string
    {
        $base = rtrim(url('/'), '/');

        return <<<MD
# KameraKita Mobile

Platform pengumpulan data video egosentris 1080p dan sensor IMU terverifikasi perangkat untuk tugas **Household** dan **Industrial**.

- **Katalog Tugas Aktif**: {$taskCount} tugas tersedia melalui `GET {$base}/api/mobile/skilled-trade/tasks`
- **Tentang**: {$base}/about
- **Kontak**: support@kamerakita.com | +62 811-0000-1618
- **Portal Admin QC**: {$base}/admin/login
MD;
    }
}
