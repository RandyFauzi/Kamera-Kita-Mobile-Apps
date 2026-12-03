@extends('public.layout')
@section('title', $title.' · KameraKita Mobile')
@section('description', $description)
@section('canonical', url($path))

@section('content')
<article class="panel padded">
    <h1>{{ $title }}</h1>
    <p class="muted">{{ $description }}</p>
    <div style="margin-top: 1rem; display: grid; gap: .75rem;">
        @foreach($body as $paragraph)
            <p>{{ $paragraph }}</p>
        @endforeach
    </div>
</article>
@endsection
