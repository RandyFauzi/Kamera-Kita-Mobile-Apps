@extends('admin.layout')
@section('title', 'Masuk Admin')
@section('content')
<section class="login-card" aria-labelledby="login-title">
    <div class="login-hero">
        <div class="login-hero-head">
            <span class="login-kicker">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/></svg>
                <span>Portal Admin &amp; QC</span>
            </span>
            <p class="login-hero-title">Satu ruang untuk <em>meninjau rekaman.</em></p>
            <p class="login-hero-copy">Kelola klip egocentric, verifikasi telemetri IMU, dan simpan keputusan QC secara terstruktur di KameraKita Mobile.</p>
        </div>

        <div class="login-art" aria-hidden="true">
            <img src="{{ asset('kamerakita-login-camera.png') }}" alt="">
        </div>

        <ul class="login-features" aria-label="Fitur utama panel admin">
            <li>
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M15 10l4.553-2.276A1 1 0 0121 8.618v6.764a1 1 0 01-1.447.894L15 14M5 18h8a2 2 0 002-2V8a2 2 0 00-2-2H5a2 2 0 00-2 2v8a2 2 0 002 2z"/></svg>
                <span>Tinjauan video &amp; revisi cepat</span>
            </li>
            <li>
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M22 12h-4l-3 9L9 3l-3 9H2"/></svg>
                <span>Validasi sensor IMU 6-axis</span>
            </li>
            <li>
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"/></svg>
                <span>Keputusan QC &amp; audit tercatat</span>
            </li>
        </ul>
    </div>

    <div class="login-panel">
        <div class="login-panel-inner">
            <div class="login-mark">
                <img src="{{ asset('kamerakita-logo.webp') }}" alt="">
                <span class="login-mark-name">KameraKita<span class="brand-accent">.ai</span></span>
            </div>

            <div class="login-heading">
                <h1 id="login-title">Masuk ke Panel Admin</h1>
                <p class="muted">Gunakan email dan kata sandi akun admin KameraKita Mobile Anda.</p>
            </div>

            <form class="login-form" method="post" action="{{ route('admin.login.store') }}">
                @csrf
                <div class="login-field">
                    <label for="email">Email admin</label>
                    <input id="email" name="email" type="email" value="{{ old('email') }}" placeholder="admin@kamerakita.com" autocomplete="username" autofocus required maxlength="254"
                        @error('email') aria-invalid="true" aria-describedby="login-email-error" @enderror>
                    @error('email')<p class="field-error" id="login-email-error" role="alert">{{ $message }}</p>@enderror
                </div>

                <div class="login-field">
                    <label for="password">Kata sandi</label>
                    <div class="login-password">
                        <input id="password" name="password" type="password" placeholder="Masukkan kata sandi" autocomplete="current-password" required maxlength="255"
                            @error('password') aria-invalid="true" aria-describedby="login-password-error" @enderror>
                        <button type="button" class="login-pw-toggle" data-password-toggle aria-controls="password" aria-pressed="false" aria-label="Tampilkan kata sandi" hidden>
                            <svg class="icon-show" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M1 12s4-8 11-8 11 8 11 8-4 8-11 8-11-8-11-8z"/><circle cx="12" cy="12" r="3"/></svg>
                            <svg class="icon-hide" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" style="display:none"><path d="M17.94 17.94A10.07 10.07 0 0112 20c-7 0-11-8-11-8a18.45 18.45 0 015.06-5.94M9.9 4.24A9.12 9.12 0 0112 4c7 0 11 8 11 8a18.5 18.5 0 01-2.16 3.19m-6.72-1.07a3 3 0 11-4.24-4.24"/><path d="M1 1l22 22"/></svg>
                        </button>
                    </div>
                    @error('password')<p class="field-error" id="login-password-error" role="alert">{{ $message }}</p>@enderror
                </div>

                <button class="primary login-submit" type="submit" data-login-submit>
                    <span>Masuk</span>
                    <svg class="btn-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12h14M12 5l7 7-7 7"/></svg>
                </button>
            </form>

            <p class="login-security-note">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="11" width="18" height="11" rx="2" ry="2"/><path d="M7 11V7a5 5 0 0110 0v4"/></svg>
                <span>Akses terbatas untuk administrator &amp; tim QC</span>
            </p>
        </div>
    </div>
</section>
<script src="{{ asset('admin-login.js') }}" defer></script>
@endsection
