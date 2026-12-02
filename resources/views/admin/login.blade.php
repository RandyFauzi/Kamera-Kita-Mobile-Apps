@extends('admin.layout')
@section('title', 'Masuk admin')
@section('content')
<section class="login-card" aria-labelledby="login-title">
    <div class="login-hero">
        <p class="login-hero-title">Satu ruang untuk <em>meninjau rekaman.</em></p>
        <p class="login-hero-copy">Kelola klip, periksa data IMU, dan simpan keputusan QC di KameraKita Mobile.</p>
        <div class="login-art" aria-hidden="true">
            <img src="{{ asset('kamerakita-login-camera.png') }}" alt="" width="1024" height="1024">
        </div>
    </div>
    <div class="login-panel">
        <div class="login-mark">
            <img src="{{ asset('kamerakita-logo.webp') }}" alt="">
            <span>KameraKita <strong>Mobile</strong></span>
        </div>
        <h1 id="login-title">Masuk admin</h1>
        <p class="muted">Gunakan akun admin KameraKita Mobile.</p>
        <form class="login-form" method="post" action="{{ route('admin.login.store') }}">
            @csrf
            <div class="login-field">
                <label for="email">Email admin</label>
                <input id="email" name="email" type="email" value="{{ old('email') }}" autocomplete="username" required maxlength="254"
                    @error('email') aria-invalid="true" aria-describedby="login-email-error" @enderror>
                @error('email')<p class="field-error" id="login-email-error" role="alert">{{ $message }}</p>@enderror
            </div>
            <div class="login-field">
                <label for="password">Kata sandi</label>
                <div class="login-password">
                    <input id="password" name="password" type="password" autocomplete="current-password" required maxlength="255"
                        @error('password') aria-invalid="true" aria-describedby="login-password-error" @enderror>
                    <button type="button" data-password-toggle aria-controls="password" aria-pressed="false" hidden>Lihat</button>
                </div>
                @error('password')<p class="field-error" id="login-password-error" role="alert">{{ $message }}</p>@enderror
            </div>
            <button class="primary login-submit" type="submit">Masuk</button>
        </form>
    </div>
</section>
<script src="{{ asset('admin-login.js') }}" defer></script>
@endsection
