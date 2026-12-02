@extends('admin.layout')
@section('title', 'Kontributor')
@section('content')
<header class="page-heading">
    <div><h1>Kontributor</h1><p>Kelola akses kontributor ke aplikasi Mobile.</p></div>
    <a class="button primary" href="#buat-akun">Buat akun pilot</a>
</header>
<div class="account-grid">
    <section class="panel">
        <header class="section-heading"><h2>Daftar akun</h2><span class="muted">{{ $contributors->total() }} akun</span></header>
        @if($contributors->isEmpty())
            <p class="empty">Belum ada akun kontributor.</p>
        @else
        <table class="data">
            <thead><tr><th scope="col">Kontributor</th><th scope="col">Klip</th><th scope="col">Status</th><th scope="col">Tindakan</th></tr></thead>
            <tbody>
            @foreach($contributors as $person)
                <tr>
                    <th scope="row">{{ $person->name }}<div class="row-meta">{{ $person->email }}</div></th>
                    <td><span class="mobile-label">Klip</span>{{ $person->clips_count }}</td>
                    <td><span class="mobile-label">Status</span><span class="badge {{ $person->active ? 'approved' : 'rejected' }}">{{ $person->active ? 'Aktif' : 'Ditangguhkan' }}</span></td>
                    <td>
                        <form method="post" action="{{ route('admin.contributors.update', $person) }}">
                            @csrf
                            @method('PATCH')
                            <input type="hidden" name="active" value="{{ $person->active ? 0 : 1 }}">
                            <button type="submit" aria-label="{{ $person->active ? 'Tangguhkan' : 'Aktifkan' }} {{ $person->name }}">{{ $person->active ? 'Tangguhkan' : 'Aktifkan' }}</button>
                        </form>
                    </td>
                </tr>
            @endforeach
            </tbody>
        </table>
        @endif
        {{ $contributors->links('admin.partials.pagination') }}
    </section>
    <section id="buat-akun" class="panel padded">
        <h2>Buat akun pilot</h2>
        <form method="post" class="stack" action="{{ route('admin.contributors.store') }}">
            @csrf
            <label for="name">Nama</label>
            <input id="name" name="name" value="{{ old('name') }}" maxlength="120" required>
            @error('name')<span class="field-error">{{ $message }}</span>@enderror
            <label for="email">Email</label>
            <input id="email" name="email" value="{{ old('email') }}" type="email" maxlength="254" required>
            @error('email')<span class="field-error">{{ $message }}</span>@enderror
            <label for="password">Kata sandi</label>
            <input id="password" name="password" type="password" autocomplete="new-password" minlength="12" required>
            @error('password')<span class="field-error">{{ $message }}</span>@enderror
            <label for="password_confirmation">Konfirmasi kata sandi</label>
            <input id="password_confirmation" name="password_confirmation" type="password" autocomplete="new-password" minlength="12" required>
            <button class="primary" type="submit">Buat akun</button>
        </form>
    </section>
</div>
@endsection
