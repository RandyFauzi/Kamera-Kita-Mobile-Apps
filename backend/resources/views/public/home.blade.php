@extends('public.layout')
@section('title', 'KameraKita Mobile · Platform Perekaman Video & IMU')
@section('description', 'Platform pengumpulan data video egosentris 1080p dan sensor IMU terverifikasi kriptografi untuk tugas Household dan Industrial.')
@section('canonical', url('/'))

@push('head')
@php
    $schema = [
        '@context' => 'https://schema.org',
        '@graph' => [
            [
                '@type' => 'Organization',
                '@id' => url('/').'#organization',
                'name' => 'KameraKita Mobile',
                'url' => url('/'),
                'logo' => asset('kamerakita-logo.webp'),
                'email' => 'support@kamerakita.com',
                'telephone' => '+6281100001618',
                'sameAs' => [
                    'https://kamerakita.id',
                    'https://github.com/RandyFauzi/Kamera-Kita-Mobile-Apps',
                ],
                'contactPoint' => [
                    '@type' => 'ContactPoint',
                    'contactType' => 'customer support',
                    'email' => 'support@kamerakita.com',
                    'telephone' => '+6281100001618',
                    'availableLanguage' => ['Indonesian', 'English'],
                ],
            ],
            [
                '@type' => 'WebSite',
                '@id' => url('/').'#website',
                'url' => url('/'),
                'name' => 'KameraKita Mobile',
                'description' => 'Portal operasional QC dan katalog tugas KameraKita Mobile.',
                'publisher' => ['@id' => url('/').'#organization'],
            ],
            [
                '@type' => 'SoftwareApplication',
                'name' => 'KameraKita Mobile',
                'operatingSystem' => 'Android',
                'applicationCategory' => 'UtilitiesApplication',
                'offers' => [
                    '@type' => 'Offer',
                    'price' => '0',
                    'priceCurrency' => 'IDR',
                ],
            ],
            [
                '@type' => 'WebPage',
                '@id' => url('/').'#webpage',
                'url' => url('/'),
                'name' => 'KameraKita Mobile · Platform Perekaman Video & IMU',
                'isPartOf' => ['@id' => url('/').'#website'],
                'about' => ['@id' => url('/').'#organization'],
            ],
        ],
    ];
@endphp
<script type="application/ld+json">{!! json_encode($schema, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE) !!}</script>
@endpush

@section('content')
<div class="kk-dashboard">
    <section class="kk-hero-card">
        <div class="kk-hero-top">
            <span class="kk-hero-kicker">● KAMERAKITA MOBILE · PILOT 1618</span>
            <span class="kk-glass-pill">{{ number_format($taskCount, 0, ',', '.') }} Task Aktif</span>
        </div>
        <h1 style="color:#fff; font-size:clamp(1.75rem, 3.2vw, 2.4rem);">Platform Perekaman Video &amp; IMU Terverifikasi</h1>
        <p class="kk-hero-sub">Mengumpulkan data video 1080p 30 FPS dan sensor IMU (Accelerometer + Gyroscope) untuk kategori Household dan Industrial dengan tanda tangan perangkat AndroidKeyStore.</p>
        <div class="kk-hero-actions">
            <a class="kk-btn-white" href="{{ route('admin.login') }}">Masuk Portal Admin</a>
            <a class="kk-btn-glass" href="{{ url('/api/mobile/skilled-trade/tasks') }}">Lihat Katalog API JSON</a>
        </div>
    </section>

    <section class="panel padded">
        <header class="kk-card-head">
            <div>
                <h2>Cari Katalog Task Publik</h2>
                <p class="muted">Telusuri tugas perekaman yang tersedia untuk grup Household atau Industrial.</p>
            </div>
        </header>
        <form id="webmcp-task-search" class="toolbar-row" style="padding:0;" toolname="search_mobile_tasks" tooldescription="Cari katalog tugas perekaman KameraKita Mobile berdasarkan grup Household atau Industrial.">
            <select name="domain" aria-label="Pilih grup task">
                <option value="">Semua grup (Household &amp; Industrial)</option>
                <option value="household">Household</option>
                <option value="industrial">Industrial</option>
            </select>
            <button type="submit" class="primary">Muat Katalog</button>
        </form>
        <div id="webmcp-task-results" class="muted" style="margin-top:.85rem;"></div>
    </section>
</div>

<script>
(() => {
    async function fetchTasks(domain) {
        const qs = domain ? `?domain=${encodeURIComponent(domain)}` : '';
        const res = await fetch(`{{ url('/api/mobile/skilled-trade/tasks') }}${qs}`, {
            headers: { 'Accept': 'application/json' },
        });
        return res.json();
    }

    const form = document.getElementById('webmcp-task-search');
    const out = document.getElementById('webmcp-task-results');
    if (form && out) {
        form.addEventListener('submit', async (e) => {
            e.preventDefault();
            const domain = new FormData(form).get('domain')?.toString() || '';
            const payload = await fetchTasks(domain);
            const items = Array.isArray(payload.data) ? payload.data : [];
            out.textContent = items.length
                ? `Ditemukan ${items.length} task: ${items.map((t) => t.task_name).join(', ')}`
                : 'Belum ada task aktif pada grup ini.';
        });
    }

    if (typeof navigator !== 'undefined' && navigator.modelContext && typeof navigator.modelContext.registerTool === 'function') {
        navigator.modelContext.registerTool({
            name: 'list_mobile_tasks',
            description: 'List active KameraKita Mobile recording tasks filtered by domain (household or industrial).',
            inputSchema: {
                type: 'object',
                properties: {
                    domain: { type: 'string', enum: ['household', 'industrial'] },
                },
            },
            execute: async (args) => fetchTasks(args?.domain || ''),
        });
    }
})();
</script>
@endsection
