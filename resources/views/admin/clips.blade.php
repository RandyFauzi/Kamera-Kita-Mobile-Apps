@extends('admin.layout')
@section('title', 'Rekaman')
@section('content')
<header class="page-heading">
    <div><h1>Rekaman</h1><p>Temukan klip berdasarkan tugas, kontributor, dan status revisi aktif.</p></div>
</header>
<section class="panel" aria-label="Filter rekaman">
    <form class="filters" method="get" action="{{ route('admin.clips') }}">
        <label>Tugas, kontributor, atau UUID<input type="search" name="q" value="{{ $filters['q'] ?? '' }}" maxlength="120"></label>
        <label>Status QC<select name="status">
            <option value="">Semua status</option>
            @foreach(App\Models\QcReview::LABELS as $value => $label)
                <option value="{{ $value }}" @selected(($filters['status'] ?? '') === $value)>{{ $label }}</option>
            @endforeach
        </select></label>
        <label>Narasi<select name="narrated">
            <option value="">Semua versi</option>
            <option value="1" @selected(($filters['narrated'] ?? '') === '1')>Bernarasi</option>
            <option value="0" @selected(($filters['narrated'] ?? '') === '0')>Tanpa narasi</option>
        </select></label>
        <label>Tanggal masuk<input type="date" name="date" value="{{ $filters['date'] ?? '' }}"></label>
        <div class="actions"><button class="primary">Terapkan</button><a href="{{ route('admin.clips') }}">Reset</a></div>
    </form>
</section>
<section class="panel">
    <header class="section-heading"><h2>Daftar rekaman</h2><span class="muted">{{ $clips->total() }} klip</span></header>
    @include('admin.partials.clip-table', ['empty' => 'Tidak ada rekaman untuk filter ini.'])
    {{ $clips->links('admin.partials.pagination') }}
</section>
@endsection
