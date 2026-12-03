<?php

namespace App\Http\Controllers;

use App\Models\Clip;
use App\Models\SupportMessage;
use App\Models\User;
use App\Services\AdminAudit;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\View\View;

class AdminSupportController extends Controller
{
    public function index(Request $request): View
    {
        Gate::authorize('viewAny', Clip::class);

        $userIds = SupportMessage::query()
            ->selectRaw('user_id, max(id) as last_id')
            ->groupBy('user_id')
            ->orderByDesc('last_id')
            ->pluck('user_id');

        $users = User::query()->whereIn('id', $userIds)->get()->keyBy('id');
        $orderedUsers = $userIds->map(fn ($id) => $users->get($id))->filter()->values();

        $selectedId = $request->integer('user') ?: $orderedUsers->first()?->id;
        $selectedUser = $selectedId ? $users->get($selectedId) : null;
        $messages = $selectedUser
            ? SupportMessage::query()->where('user_id', $selectedUser->id)->orderBy('id')->get()
            : collect();

        return view('admin.support', compact('orderedUsers', 'selectedUser', 'messages'));
    }

    public function reply(Request $request, User $user, AdminAudit $audit): RedirectResponse
    {
        Gate::authorize('manage', User::class);

        $data = $request->validate([
            'message' => 'required|string|max:2000',
        ], [
            'message.required' => 'Tulis pesan balasan terlebih dahulu.',
        ]);

        $text = trim($data['message']);
        abort_if($text === '', 422, 'Pesan balasan tidak boleh kosong.');

        $msg = SupportMessage::create([
            'user_id' => $user->id,
            'sender' => 'admin',
            'message' => $text,
        ]);

        $audit->record($request->user('admin'), 'support.replied', 'user', $user->id, [
            'support_message_id' => $msg->id,
        ]);

        return redirect()->route('admin.support', ['user' => $user->id])->with('status', 'Balasan terkirim ke aplikasi Mobile.');
    }
}
