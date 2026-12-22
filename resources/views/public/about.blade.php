@extends('public.layout')
@section('title', 'Tentang Kami · KameraKita Mobile')
@section('description', $description)
@section('canonical', url('/about'))

@section('content')
<div class="pub-container">
    <section class="pub-about-banner" style="background-image: url('{{ asset('images/about-hero.jpg') }}');">
        <h1>Tentang Kami</h1>
        <p>KameraKita Mobile &middot; Pilot 1618</p>
    </section>
</div>

<section class="pub-section">
    <div class="pub-container">
        <span class="pub-tag">Prinsip Kami</span>
        <p class="pub-statement">
            KameraKita dibangun dari gagasan sederhana:
            <span class="pub-statement-muted">pengumpulan data kerja harus terasa jelas,</span>
            bukan rumit. Kami fokus pada aktivitas nyata.
        </p>

        <div class="pub-principles-grid">
            <article class="pub-principle-card">
                <div class="pub-icon-box" aria-hidden="true">
                    <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="9"/><path d="M12 8v4l3 2"/></svg>
                </div>
                <h3>Jelas &amp; Terarah</h3>
                <p>Setiap tugas dilengkapi langkah kerja yang ringkas agar kontributor bisa merekam dengan benar sejak awal.</p>
            </article>

            <article class="pub-principle-card">
                <div class="pub-icon-box" aria-hidden="true">
                    <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 6 9 17l-5-5"/></svg>
                </div>
                <h3>Verifikasi Otomatis</h3>
                <p>Kelengkapan video, sensor gerak, dan kualitas teknis diperiksa langsung di perangkat sebelum dikirim.</p>
            </article>

            <article class="pub-principle-card">
                <div class="pub-icon-box" aria-hidden="true">
                    <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect width="18" height="11" x="3" y="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg>
                </div>
                <h3>Privasi Terjaga</h3>
                <p>Seluruh rekaman disimpan secara terenkripsi dan hanya dapat diakses oleh tim peninjau berwenang.</p>
            </article>
        </div>
    </div>
</section>

<section class="pub-section pub-steps-section">
    <div class="pub-container">
        <div class="pub-about-split">
            <div>
                <h2>Tentang Platform</h2>
                <p>
                    KameraKita Mobile menghubungkan aplikasi perekaman di perangkat Android dengan portal peninjauan berbasis web untuk mengumpulkan video aktivitas kerja dan data sensor gerak yang konsisten.
                </p>
                <p>
                    Dirancang untuk mendukung tugas rumah tangga maupun industri dengan alur pemeriksaan kualitas yang transparan dan mudah diikuti.
                </p>
            </div>
            <div class="pub-metrics-2x2" aria-label="Metrik platform">
                <div>
                    <div class="pub-metric-num">{{ $taskCount > 0 ? $taskCount : 55 }}+</div>
                    <div class="pub-metric-lbl">Tugas aktif siap direkam</div>
                </div>
                <div>
                    <div class="pub-metric-num">2 Grup</div>
                    <div class="pub-metric-lbl">Household &amp; Industrial</div>
                </div>
                <div>
                    <div class="pub-metric-num">100%</div>
                    <div class="pub-metric-lbl">Pemeriksaan kualitas lokal</div>
                </div>
                <div>
                    <div class="pub-metric-num">3 Langkah</div>
                    <div class="pub-metric-lbl">Alur rekam hingga tinjau</div>
                </div>
            </div>
        </div>
    </div>
</section>

<section class="pub-section">
    <div class="pub-container">
        <h2 class="pub-section-title">Alur Kerja Kami</h2>
        <p class="pub-section-desc">Proses perekaman dibuat sederhana dan terukur di setiap tahap.</p>

        <div class="pub-work-split">
            <div class="pub-work-visual" style="background-image: url('{{ asset('images/about-workflow.jpg') }}');">
                <span class="pub-work-badge">Pilot 1618</span>
                <div>
                    <h3>Siap Memulai Rekaman?</h3>
                    <p>Lihat daftar tugas aktif yang tersedia atau masuk ke portal peninjauan.</p>
                    <a class="pub-btn pub-btn-secondary pub-btn-sm" href="{{ url('/#katalog') }}">Lihat Katalog Tugas</a>
                </div>
            </div>

            <div class="pub-work-list">
                <div class="pub-work-row">
                    <div class="pub-work-icon" aria-hidden="true">
                        <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 11l3 3L22 4"/><path d="M21 12v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11"/></svg>
                    </div>
                    <div>
                        <h3>Pilih Tugas di Katalog</h3>
                        <p>Tentukan kategori tugas Household atau Industrial dan baca panduan singkat sebelum mulai.</p>
                    </div>
                </div>

                <div class="pub-work-row">
                    <div class="pub-work-icon" aria-hidden="true">
                        <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/></svg>
                    </div>
                    <div>
                        <h3>Siapkan Area Kerja &amp; SOP</h3>
                        <p>Pastikan pencahayaan cukup, kedua tangan terlihat, dan area bebas dari informasi pribadi.</p>
                    </div>
                </div>

                <div class="pub-work-row">
                    <div class="pub-work-icon" aria-hidden="true">
                        <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M14.5 4h-5L7 7H4a2 2 0 0 0-2 2v9a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2V9a2 2 0 0 0-2-2h-3l-2.5-3z"/><circle cx="12" cy="13" r="3"/></svg>
                    </div>
                    <div>
                        <h3>Rekam Video &amp; Sensor Gerak</h3>
                        <p>Aplikasi merekam video secara stabil beserta data gerak perangkat secara bersamaan.</p>
                    </div>
                </div>

                <div class="pub-work-row">
                    <div class="pub-work-icon" aria-hidden="true">
                        <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="17 8 12 3 7 8"/><line x1="12" x2="12" y1="3" y2="15"/></svg>
                    </div>
                    <div>
                        <h3>Pemeriksaan Otomatis &amp; Kirim</h3>
                        <p>Sistem memeriksa kelengkapan rekaman sebelum dikirim ke portal QC untuk peninjauan akhir.</p>
                    </div>
                </div>
            </div>
        </div>
    </div>
</section>
@endsection
