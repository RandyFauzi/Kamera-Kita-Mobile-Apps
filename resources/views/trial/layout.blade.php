<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="robots" content="noindex, nofollow, noarchive">
    <title>@yield('title') · KameraKita.ai Trial Dataset</title>
    <link rel="icon" href="{{ asset('kamerakita-logo.webp') }}" type="image/webp">
    <link rel="apple-touch-icon" href="{{ asset('kamerakita-logo.webp') }}">
    <link rel="stylesheet" href="{{ asset('admin.css') }}">
</head>
<body class="kk-trial-body">
<header class="kk-trial-header">
    <div class="kk-trial-container kk-trial-header-inner">
        <a class="brand" href="{{ route('trial.index') }}" style="padding:0">
            <img class="brand-img" src="{{ asset('kamerakita-logo.webp') }}" alt="">
            <span class="brand-name">KameraKita<span class="brand-accent">.ai</span></span>
        </a>
        <div class="kk-trial-badges">
            <span class="badge approved">QC Verified Samples</span>
            <span class="tz-pill">Read-Only Trial Access</span>
        </div>
    </div>
</header>

<main class="kk-trial-container kk-trial-main">
    @yield('content')
</main>

<footer class="kk-trial-footer">
    <div class="kk-trial-container kk-trial-footer-inner">
        <span>KameraKita.ai · Egocentric Physical-AI Dataset Trial Portal</span>
        <span>Akses hanya-baca (Read-Only) · Data pribadi kontributor telah dianonimkan</span>
    </div>
</footer>
</body>
</html>
