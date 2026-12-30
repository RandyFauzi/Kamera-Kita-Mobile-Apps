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
<div class="shell">
    @include('admin.partials.sidebar')
    <div class="workspace">
        @include('admin.partials.topbar')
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
