<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>@yield('title') · KameraKita Mobile</title>
    <link rel="stylesheet" href="{{ asset('admin.css') }}">
</head>
<body>
<a class="skip" href="#konten">Langsung ke konten</a>
@if(auth('admin')->check())
<div class="shell">
    <aside class="sidebar">
        <a class="brand" href="{{ route('admin.home') }}">
            <span class="brand-logo"><img src="{{ asset('kamerakita-logo.webp') }}" alt=""></span>
            <span>KameraKita Mobile <small>ADMIN PILOT</small></span>
        </a>
        <nav aria-label="Navigasi admin">
            @foreach(['home' => 'Ringkasan', 'clips' => 'Rekaman', 'contributors' => 'Kontributor'] as $section => $label)
                @if($section !== 'contributors' || auth('admin')->user()->can('manage', App\Models\User::class))
                    <a href="{{ route('admin.'.$section) }}" @if(request()->routeIs('admin.'.$section, 'admin.'.$section.'.*')) aria-current="page" @endif>{{ $label }}</a>
                @endif
            @endforeach
        </nav>
        <form class="signout" method="post" action="{{ route('admin.logout') }}">
            @csrf
            <span>{{ auth('admin')->user()->email }}</span>
            <button type="submit">Keluar</button>
        </form>
    </aside>
    <main id="konten" tabindex="-1" class="main">
        <header class="topline"><span>Operasional Mobile</span><span>WITA · Asia/Makassar</span></header>
        @if(session('status'))<p class="notice success" role="status">{{ session('status') }}</p>@endif
        @include('admin.partials.errors')
        @yield('content')
    </main>
</div>
@else
<main id="konten" tabindex="-1" class="login-shell">
    @yield('content')
</main>
@endif
</body>
</html>
