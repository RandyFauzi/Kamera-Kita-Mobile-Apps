<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\View\View;

class AdminAuditController extends Controller
{
    public function index(): View
    {
        Gate::authorize('manage', User::class);

        $events = DB::table('audit_events')
            ->leftJoin('admin_users', 'admin_users.id', '=', 'audit_events.admin_user_id')
            ->select('audit_events.*', 'admin_users.email as admin_email', 'admin_users.role as admin_role')
            ->orderByDesc('audit_events.id')
            ->paginate(25);

        return view('admin.audit', compact('events'));
    }
}
