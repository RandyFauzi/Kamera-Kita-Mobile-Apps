@extends('public.layout')
@section('title', $title.' · KameraKita Mobile')
@section('description', $description)
@section('canonical', url($path))

@section('content')
<div class="pub-container">
    <article class="pub-article">
        <h1>{{ $title }}</h1>
        <p class="pub-article-desc">{{ $description }}</p>
        <div class="pub-article-body">
            @foreach($body as $paragraph)
                <p>{{ $paragraph }}</p>
            @endforeach
        </div>
    </article>
</div>
@endsection
