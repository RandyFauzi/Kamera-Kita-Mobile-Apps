<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>@yield('title', 'KameraKita Mobile · Platform Perekaman Video & IMU')</title>
    <meta name="description" content="@yield('description', 'Platform pengumpulan data video egosentris 1080p dan sensor IMU terverifikasi perangkat untuk tugas Household dan Industrial.')">
    <link rel="canonical" href="@yield('canonical', url('/'))">
    <link rel="alternate" type="text/markdown" href="{{ url('/llms.txt') }}">
    <link rel="icon" href="{{ asset('kamerakita-logo.webp') }}" type="image/webp">
    <link rel="apple-touch-icon" href="{{ asset('kamerakita-logo.webp') }}">
    <link rel="stylesheet" href="{{ asset('admin.css') }}">
    @stack('head')
</head>
<body>
<header class="topbar">
    <a class="brand" style="padding:0; border:0;" href="{{ url('/') }}">
        <img class="brand-img" src="{{ asset('kamerakita-logo.webp') }}" alt="KameraKita Mobile">
        <span class="brand-name">KameraKita<span class="brand-accent">.ai</span></span>
    </a>
    <nav class="actions" aria-label="Navigasi publik">
        <a href="{{ url('/about') }}">Tentang</a>
        <a href="{{ url('/contact') }}">Kontak</a>
        <a href="{{ url('/terms') }}">Ketentuan</a>
        <a class="button primary btn-sm" href="{{ route('admin.login') }}">Portal Admin</a>
    </nav>
</header>
<main class="main" style="max-width: 72rem; margin-inline: auto;">
    @yield('content')
</main>
<footer class="main" style="max-width: 72rem; margin-inline: auto; padding-top: 0;">
    <div class="panel padded" style="display:flex; justify-content:space-between; flex-wrap:wrap; gap:1rem; font-size:.86rem;">
        <span class="muted">&copy; {{ date('Y') }} KameraKita Mobile · Pilot 1618</span>
        <div class="actions">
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
