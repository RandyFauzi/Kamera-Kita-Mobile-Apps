<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>@yield('title') · KameraKita Mobile</title>
    <link rel="icon" href="{{ asset('kamerakita-logo.webp') }}" type="image/webp">
    <link rel="apple-touch-icon" href="{{ asset('kamerakita-logo.webp') }}">
    <link rel="stylesheet" href="{{ asset('admin.css') }}">
    <script src="{{ asset('admin-select.js') }}" defer></script>
    <script src="{{ asset('admin-modal.js') }}" defer></script>
    <script src="{{ asset('admin-motion.js') }}" defer></script>
</head>
<body>
<a class="skip" href="#konten">Langsung ke konten</a>
@if(auth('admin')->check())
@php
    $admin = auth('admin')->user();
    $isManager = $admin->can('manage', App\Models\User::class);
    $initial = strtoupper(substr($admin->email, 0, 1));
    $displayName = ucfirst(strtok($admin->email, '@') ?: $admin->email);
@endphp
<div class="shell">
    <aside class="sidebar">
        <a class="brand" href="{{ route('admin.home') }}">
            <img class="brand-img" src="{{ asset('kamerakita-logo.webp') }}" alt="">
            <span class="brand-name">KameraKita<span class="brand-accent">.ai</span></span>
        </a>
        <nav aria-label="Navigasi admin">
            <div class="nav-group">MENU UTAMA</div>
            <a href="{{ route('admin.home') }}" @if(request()->routeIs('admin.home')) aria-current="page" @endif>
                <svg class="nav-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0h6"/></svg>
                <span>Ringkasan</span>
            </a>
            @if($isManager)
            <a href="{{ route('admin.tasks') }}" @if(request()->routeIs('admin.tasks', 'admin.tasks.*')) aria-current="page" @endif>
                <svg class="nav-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-6 9l2 2 4-4"/></svg>
                <span>Daftar Task</span>
            </a>
            @endif
            <a href="{{ route('admin.clips') }}" @if(request()->routeIs('admin.clips', 'admin.clips.*')) aria-current="page" @endif>
                <svg class="nav-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M15 10l4.553-2.276A1 1 0 0121 8.618v6.764a1 1 0 01-1.447.894L15 14M5 18h8a2 2 0 002-2V8a2 2 0 00-2-2H5a2 2 0 00-2 2v8a2 2 0 002 2z"/></svg>
                <span>Rekaman</span>
            </a>
            <a href="{{ route('admin.support') }}" @if(request()->routeIs('admin.support', 'admin.support.*')) aria-current="page" @endif>
                <svg class="nav-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M8 10h.01M12 10h.01M16 10h.01M9 16H5a2 2 0 01-2-2V6a2 2 0 012-2h14a2 2 0 012 2v8a2 2 0 01-2 2h-5l-5 5v-5z"/></svg>
                <span>Dukungan</span>
            </a>

            @if($isManager)
            <details class="nav-accordion" @if(request()->routeIs('admin.contributors*')) open @endif>
                <summary class="nav-group-toggle">
                    <span>MODUL ADMIN</span>
                    <svg class="nav-chevron" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 9l6 6 6-6"/></svg>
                </summary>
                <div class="nav-sub">
                    <a href="{{ route('admin.contributors') }}" @if(request()->routeIs('admin.contributors', 'admin.contributors.*')) aria-current="page" @endif>
                        <svg class="nav-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z"/></svg>
                        <span>Kontributor</span>
                    </a>
                </div>
            </details>
            @endif

            @if($isManager)
            <details class="nav-accordion" @if(request()->routeIs('admin.audit*', 'admin.admins*')) open @endif>
                <summary class="nav-group-toggle">
                    <span>SISTEM AKSES</span>
                    <svg class="nav-chevron" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 9l6 6 6-6"/></svg>
                </summary>
                <div class="nav-sub">
                    <a href="{{ route('admin.admins') }}" @if(request()->routeIs('admin.admins', 'admin.admins.*')) aria-current="page" @endif>
                        <svg class="nav-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 15v2m-6 4h12a2 2 0 002-2v-6a2 2 0 00-2-2H6a2 2 0 00-2 2v6a2 2 0 002 2zm10-10V7a4 4 0 00-8 0v4h8z"/></svg>
                        <span>Akun Admin</span>
                    </a>
                    <a href="{{ route('admin.audit') }}" @if(request()->routeIs('admin.audit', 'admin.audit.*')) aria-current="page" @endif>
                        <svg class="nav-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"/></svg>
                        <span>Log Audit</span>
                    </a>
                </div>
            </details>
            @endif
        </nav>
        <form class="signout" method="post" action="{{ route('admin.logout') }}">
            @csrf
            <div class="user-foot">
                <span class="user-avatar" aria-hidden="true">{{ $initial }}</span>
                <div class="user-meta">
                    <span class="admin-email" title="{{ $admin->email }}">{{ $displayName }}</span>
                    <small>{{ strtoupper($admin->role) }}</small>
                </div>
            </div>
            <button type="submit" class="logout-icon-btn" title="Keluar" aria-label="Keluar">
                <svg class="nav-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M17 16l4-4m0 0l-4-4m4 4H7m6 4v1a3 3 0 01-3 3H6a3 3 0 01-3-3V7a3 3 0 013-3h4a3 3 0 013 3v1"/></svg>
            </button>
        </form>
    </aside>
    <div class="workspace">
        <header class="topbar">
            <span class="topbar-title">@yield('title')</span>
            <div class="topbar-right">
                <span class="tz-pill">WITA · Asia/Makassar</span>
            </div>
        </header>
        <main id="konten" tabindex="-1" class="main">
            @if(session('status'))<p class="notice success" role="status">{{ session('status') }}</p>@endif
            @include('admin.partials.errors')
            @yield('content')
        </main>
    </div>
</div>
@else
<main id="konten" tabindex="-1" class="login-shell">
    @yield('content')
</main>
@endif
</body>
</html>
