@extends('public.layout')
@section('title', 'KameraKita Mobile · Platform Perekaman Tugas Terverifikasi')
@section('description', 'Panduan perekaman video dan sensor gerak untuk tugas Household dan Industrial dengan standar terverifikasi.')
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
                'name' => 'KameraKita Mobile · Platform Perekaman Tugas Terverifikasi',
                'isPartOf' => ['@id' => url('/').'#website'],
                'about' => ['@id' => url('/').'#organization'],
            ],
        ],
    ];
@endphp
<script type="application/ld+json">{!! json_encode($schema, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE) !!}</script>
@endpush

@section('content')
<section class="pub-hero">
    <div class="pub-container">
        <div class="pub-hero-content">
            <div class="pub-eyebrow">KameraKita Mobile &middot; Pilot 1618</div>
            <h1>Rekam Aktivitas Kerja dengan Standar Terverifikasi</h1>
            <p class="pub-hero-sub">
                Panduan rekam video dan sensor gerak untuk tugas rumah tangga maupun industri. Praktis diikuti, aman di perangkat, dan siap ditinjau.
            </p>
            <div class="pub-hero-cta">
                <a class="pub-btn pub-btn-primary" href="#katalog">Jelajahi Katalog Tugas</a>
                <a class="pub-btn pub-btn-secondary" href="{{ route('admin.login') }}">Masuk Portal Admin</a>
            </div>
            <div class="pub-stats" aria-label="Ringkasan platform">
                <div>
                    <div class="pub-stat-val">{{ number_format($taskCount, 0, ',', '.') }} Tugas</div>
                    <div class="pub-stat-lbl">Aktif siap direkam</div>
                </div>
                <div>
                    <div class="pub-stat-val">2 Kategori</div>
                    <div class="pub-stat-lbl">Household &amp; Industrial</div>
                </div>
                <div>
                    <div class="pub-stat-val">Otomatis</div>
                    <div class="pub-stat-lbl">Pemeriksaan kualitas &amp; perangkat</div>
                </div>
            </div>
        </div>
    </div>
</section>

<section class="pub-section" id="katalog">
    <div class="pub-container">
        <div class="pub-section-head">
            <div>
                <h2 class="pub-section-title">Katalog Tugas Publik</h2>
                <p class="pub-section-desc">Pilih kategori atau cari tugas yang tersedia untuk direkam.</p>
            </div>
            <a class="pub-api-link" href="{{ url('/api/mobile/skilled-trade/tasks') }}">
                Lihat Data JSON
                <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M7 17l9.2-9.2M17 17V7H7"/></svg>
            </a>
        </div>

        <form id="webmcp-task-search" class="pub-toolbar" toolname="search_mobile_tasks" tooldescription="Cari katalog tugas perekaman KameraKita Mobile berdasarkan grup Household atau Industrial.">
            <select name="domain" id="domain-select" class="sr-only" aria-label="Pilih grup task">
                <option value="">Semua grup (Household &amp; Industrial)</option>
                <option value="household">Household</option>
                <option value="industrial">Industrial</option>
            </select>

            <div class="pub-pills" role="tablist" aria-label="Filter kategori tugas">
                <button type="button" class="pub-pill active" data-domain="">Semua</button>
                <button type="button" class="pub-pill" data-domain="household">Household</button>
                <button type="button" class="pub-pill" data-domain="industrial">Industrial</button>
            </div>

            <div class="pub-search-wrap">
                <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                    <circle cx="11" cy="11" r="8"/><path d="m21 21-4.3-4.3"/>
                </svg>
                <input type="search" id="task-query" class="pub-search-input" placeholder="Cari nama tugas..." aria-label="Cari nama tugas">
            </div>
        </form>

        <div id="webmcp-task-results" class="pub-task-grid" aria-live="polite">
            <div class="pub-empty">Memuat daftar tugas...</div>
        </div>
    </div>
</section>

<section class="pub-section pub-steps-section" id="cara-kerja">
    <div class="pub-container">
        <h2 class="pub-section-title">Alur Kerja Sederhana</h2>
        <p class="pub-section-desc">Tiga langkah dari persiapan hingga pengiriman rekaman.</p>

        <div class="pub-steps-grid">
            <div class="pub-step">
                <div class="pub-step-num">1</div>
                <h3>Pilih Tugas</h3>
                <p>Buka katalog tugas di aplikasi KameraKita dan baca panduan langkah serta area kerja yang disarankan.</p>
            </div>
            <div class="pub-step">
                <div class="pub-step-num">2</div>
                <h3>Rekam Sesuai Panduan</h3>
                <p>Gunakan posisi kamera horizontal dengan kedua tangan dan objek kerja terlihat jelas sepanjang tugas.</p>
            </div>
            <div class="pub-step">
                <div class="pub-step-num">3</div>
                <h3>Periksa &amp; Kirim</h3>
                <p>Aplikasi mengecek kelengkapan video dan sensor secara otomatis sebelum Anda mengirimkannya ke server.</p>
            </div>
        </div>
    </div>
</section>

<script>
(() => {
    const endpoint = @json(url('/api/mobile/skilled-trade/tasks'));
    const form = document.getElementById('webmcp-task-search');
    const select = document.getElementById('domain-select');
    const pills = document.querySelectorAll('.pub-pill');
    const queryInput = document.getElementById('task-query');
    const out = document.getElementById('webmcp-task-results');
    let cachedTasks = [];

    async function fetchTasks(domain) {
        const qs = domain ? `?domain=${encodeURIComponent(domain)}` : '';
        const res = await fetch(`${endpoint}${qs}`, {
            headers: { 'Accept': 'application/json' },
        });
        return res.json();
    }

    function escapeHtml(value) {
        return String(value ?? '').replace(/[&<>"']/g, (ch) => ({
            '&': '&amp;',
            '<': '&lt;',
            '>': '&gt;',
            '"': '&quot;',
            "'": '&#39;',
        }[ch]));
    }

    function renderTasks() {
        if (!out) return;
        const q = (queryInput?.value || '').trim().toLowerCase();
        const items = cachedTasks.filter((t) => {
            if (!q) return true;
            const name = String(t.task_name || '').toLowerCase();
            const cat = String(t.category || '').toLowerCase();
            return name.includes(q) || cat.includes(q);
        });

        if (!items.length) {
            out.innerHTML = '<div class="pub-empty">Belum ada tugas yang cocok pada kategori ini.</div>';
            return;
        }

        out.innerHTML = items.map((t) => {
            const domain = String(t.domain || 'household').toLowerCase();
            const badgeClass = domain === 'industrial' ? 'pub-badge-industrial' : 'pub-badge-household';
            const minutes = t.estimated_minutes ? `${escapeHtml(t.estimated_minutes)} menit` : '10–15 menit';
            return `
                <article class="pub-task-card">
                    <div>
                        <div class="pub-task-top">
                            <span class="pub-badge ${badgeClass}">${escapeHtml(domain)}</span>
                            <span class="pub-task-meta">${minutes}</span>
                        </div>
                        <h3 class="pub-task-title">${escapeHtml(t.task_name || 'Tugas')}</h3>
                        <p class="pub-task-cat">${escapeHtml(t.category || 'Umum')}</p>
                    </div>
                </article>
            `;
        }).join('');
    }

    async function loadDomain(domain) {
        if (!out) return;
        out.innerHTML = '<div class="pub-empty">Memuat daftar tugas...</div>';
        try {
            const payload = await fetchTasks(domain);
            cachedTasks = Array.isArray(payload.data) ? payload.data : [];
            renderTasks();
        } catch (_) {
            out.innerHTML = '<div class="pub-empty">Gagal memuat katalog tugas. Silakan coba lagi.</div>';
        }
    }

    pills.forEach((btn) => {
        btn.addEventListener('click', () => {
            pills.forEach((b) => b.classList.remove('active'));
            btn.classList.add('active');
            const domain = btn.dataset.domain || '';
            if (select) select.value = domain;
            loadDomain(domain);
        });
    });

    if (queryInput) {
        queryInput.addEventListener('input', renderTasks);
    }

    if (form) {
        form.addEventListener('submit', (e) => {
            e.preventDefault();
            const domain = select ? select.value : '';
            loadDomain(domain);
        });
    }

    loadDomain('');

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
