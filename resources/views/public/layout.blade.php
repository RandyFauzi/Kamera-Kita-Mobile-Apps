<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>@yield('title', 'KameraKita Mobile · Platform Perekaman Tugas Terverifikasi')</title>
    <meta name="description" content="@yield('description', 'Panduan perekaman video dan sensor gerak untuk tugas Household dan Industrial dengan standar terverifikasi.')">
    <link rel="canonical" href="@yield('canonical', url('/'))">
    <link rel="alternate" type="text/markdown" href="{{ url('/llms.txt') }}">
    <link rel="icon" href="{{ asset('kamerakita-logo.webp') }}" type="image/webp">
    <link rel="apple-touch-icon" href="{{ asset('kamerakita-logo.webp') }}">
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600&family=Plus+Jakarta+Sans:wght@600;700;800&display=swap" rel="stylesheet">
    <link rel="stylesheet" href="{{ asset('public.css') }}">
    @stack('head')
</head>
<body>
<header class="pub-header">
    <div class="pub-container pub-nav-inner">
        <a class="pub-brand" href="{{ url('/') }}">
            <img class="pub-brand-img" src="{{ asset('kamerakita-logo.webp') }}" alt="KameraKita Mobile">
            <span class="pub-brand-name">KameraKita<span class="pub-brand-accent">.ai</span></span>
        </a>
        <nav class="pub-nav-links" aria-label="Navigasi publik">
            <a class="pub-nav-link" href="{{ url('/#katalog') }}">Katalog Tugas</a>
            <a class="pub-nav-link {{ request()->is('about') ? 'active' : '' }}" href="{{ url('/about') }}">Tentang</a>
            <a class="pub-nav-link {{ request()->is('contact') ? 'active' : '' }}" href="{{ url('/contact') }}">Kontak</a>
            <a class="pub-nav-link {{ request()->is('terms') ? 'active' : '' }}" href="{{ url('/terms') }}">Ketentuan</a>
        </nav>
        <div>
            <a class="pub-btn pub-btn-primary pub-btn-sm" href="{{ route('admin.login') }}">Portal Admin</a>
        </div>
    </div>
</header>

<main class="pub-main">
    @yield('content')
</main>

<footer class="pub-footer">
    <div class="pub-container pub-footer-inner">
        <span class="pub-footer-copy">&copy; {{ date('Y') }} KameraKita Mobile &middot; Pilot 1618</span>
        <div class="pub-footer-links">
            <a href="mailto:support@kamerakita.com">support@kamerakita.com</a>
            <a href="tel:+6281100001618">+62 811-0000-1618</a>
            <a href="{{ url('/about') }}">Tentang</a>
            <a href="{{ url('/contact') }}">Kontak</a>
            <a href="{{ url('/terms') }}">Ketentuan</a>
            <a href="{{ url('/llms.txt') }}">llms.txt</a>
        </div>
    </div>
</footer>
</body>
</html>
