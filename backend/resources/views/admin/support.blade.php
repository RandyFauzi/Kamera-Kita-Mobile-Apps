@extends('admin.layout')
@section('title', 'Dukungan')
@section('content')
<header class="page-heading">
    <div>
        <h1>Dukungan Kontributor</h1>
        <p>Pantau dan balas pesan chat bantuan yang dikirim dari aplikasi KameraKita Mobile.</p>
    </div>
</header>

@if($orderedUsers->isEmpty())
    <section class="panel"><p class="empty">Belum ada pesan dukungan dari kontributor.</p></section>
@else
<div class="support-grid">
    <aside class="panel">
        <header class="section-heading"><h2>Percakapan</h2><span class="badge">{{ $orderedUsers->count() }}</span></header>
        <ul class="thread-list">
            @foreach($orderedUsers as $person)
                <li>
                    <a class="thread-item @if($selectedUser && $selectedUser->id === $person->id) is-active @endif" href="{{ route('admin.support', ['user' => $person->id]) }}">
                        <strong>{{ $person->name }}</strong>
                        <span>{{ $person->email }}</span>
                    </a>
                </li>
            @endforeach
        </ul>
    </aside>

    <section class="panel padded">
        @if($selectedUser)
            <div class="support-head">
                <div>
                    <h2>{{ $selectedUser->name }}</h2>
                    <p class="muted">{{ $selectedUser->email }}</p>
                </div>
            </div>
            <div class="chat-stream">
                @foreach($messages as $msg)
                    <div class="chat-bubble {{ $msg->sender === 'user' ? 'is-user' : 'is-staff' }}">
                        <div class="chat-meta">
                            <span>{{ $msg->sender === 'user' ? $selectedUser->name : ($msg->sender === 'admin' ? 'Admin' : 'Bot Pilot 1618') }}</span>
                            @if($msg->created_at)
                                <time datetime="{{ $msg->created_at->toAtomString() }}">{{ $msg->created_at->setTimezone('Asia/Makassar')->format('d/m H:i') }}</time>
                            @endif
                        </div>
                        <p>{{ $msg->message }}</p>
                    </div>
                @endforeach
            </div>
            @can('manage', App\Models\User::class)
            <form method="post" class="stack" action="{{ route('admin.support.reply', $selectedUser) }}">
                @csrf
                <label for="support-reply">Balas sebagai Admin</label>
                <textarea id="support-reply" name="message" rows="3" maxlength="2000" required placeholder="Tulis balasan untuk kontributor...">{{ old('message') }}</textarea>
                <div class="actions"><button class="primary" type="submit">Kirim balasan</button></div>
            </form>
            @endcan
        @endif
    </section>
</div>
@endif
@endsection
