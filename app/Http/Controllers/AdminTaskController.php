<?php

namespace App\Http\Controllers;

use App\Models\SkilledTradeTask;
use App\Models\User;
use App\Services\AdminAudit;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;
use Illuminate\View\View;

class AdminTaskController extends Controller
{
    public function index(Request $request): View
    {
        Gate::authorize('manage', User::class);
        $filters = $request->validate([
            'domain' => ['nullable', Rule::in(array_keys(SkilledTradeTask::DOMAINS))],
            'q' => 'nullable|string|max:120',
            'category' => 'nullable|string|max:120',
            'status' => 'nullable|in:active,inactive',
        ]);

        $selectedDomain = $filters['domain'] ?? null;
        $categories = SkilledTradeTask::CATEGORIES;
        $domains = SkilledTradeTask::DOMAINS;

        $domainStats = [];
        foreach (array_keys($domains) as $key) {
            $domainStats[$key] = [
                'total' => SkilledTradeTask::query()->where('domain', $key)->count(),
                'active' => SkilledTradeTask::query()->where('domain', $key)->where('active', true)->count(),
            ];
        }

        if ($selectedDomain === null) {
            return view('admin.tasks', [
                'selectedDomain' => null,
                'domains' => $domains,
                'domainStats' => $domainStats,
                'categories' => $categories,
                'filters' => $filters,
            ]);
        }

        $query = SkilledTradeTask::query()->where('domain', $selectedDomain);
        if (! empty($filters['q'])) {
            $term = '%'.strtr(mb_strtolower($filters['q']), ['!' => '!!', '%' => '!%', '_' => '!_']).'%';
            $query->where(function ($search) use ($term): void {
                $search->whereRaw("lower(task_name) like ? escape '!'", [$term])
                    ->orWhereRaw("lower(category) like ? escape '!'", [$term])
                    ->orWhereRaw("lower(coalesce(description, '')) like ? escape '!'", [$term]);
            });
        }
        if (! empty($filters['category'])) {
            $query->where('category', $filters['category']);
        }
        if (($filters['status'] ?? '') === 'active') {
            $query->where('active', true);
        } elseif (($filters['status'] ?? '') === 'inactive') {
            $query->where('active', false);
        }

        $tasks = $query->orderBy('sort_order')->orderBy('id')->paginate(20)->withQueryString();
        $stats = [
            'total' => SkilledTradeTask::query()->where('domain', $selectedDomain)->count(),
            'active' => SkilledTradeTask::query()->where('domain', $selectedDomain)->where('active', true)->count(),
            'inactive' => SkilledTradeTask::query()->where('domain', $selectedDomain)->where('active', false)->count(),
            'categories' => SkilledTradeTask::query()->where('domain', $selectedDomain)->distinct('category')->count('category'),
        ];

        return view('admin.tasks', compact('selectedDomain', 'domains', 'domainStats', 'tasks', 'filters', 'stats', 'categories'));
    }

    public function store(Request $request, AdminAudit $audit): RedirectResponse
    {
        Gate::authorize('manage', User::class);
        $payload = $this->validateTask($request);
        $task = SkilledTradeTask::create($payload);
        $audit->record($request->user('admin'), 'task.created', 'skilled_trade_task', $task->id, [
            'domain' => $task->domain,
            'task_name' => $task->task_name,
            'category' => $task->category,
        ]);

        return redirect()->route('admin.tasks', ['domain' => $task->domain])->with('status', 'Task baru ditambahkan dan langsung tersedia di aplikasi Mobile.');
    }

    public function edit(SkilledTradeTask $task): View
    {
        Gate::authorize('manage', User::class);
        $categories = SkilledTradeTask::CATEGORIES;
        $domains = SkilledTradeTask::DOMAINS;

        return view('admin.task-edit', compact('task', 'categories', 'domains'));
    }

    public function update(Request $request, SkilledTradeTask $task, AdminAudit $audit): RedirectResponse
    {
        Gate::authorize('manage', User::class);
        $payload = $this->validateTask($request);
        $task->update($payload);
        $audit->record($request->user('admin'), 'task.updated', 'skilled_trade_task', $task->id, [
            'domain' => $task->domain,
            'task_name' => $task->task_name,
        ]);

        return redirect()->route('admin.tasks', ['domain' => $task->domain])->with('status', 'Perubahan task disimpan.');
    }

    public function toggle(Request $request, SkilledTradeTask $task, AdminAudit $audit): RedirectResponse
    {
        Gate::authorize('manage', User::class);
        $task->update(['active' => ! $task->active]);
        $audit->record($request->user('admin'), $task->active ? 'task.activated' : 'task.deactivated', 'skilled_trade_task', $task->id);

        return back()->with('status', $task->active ? 'Task diaktifkan.' : 'Task dinonaktifkan.');
    }

    public function destroy(Request $request, SkilledTradeTask $task, AdminAudit $audit): RedirectResponse
    {
        Gate::authorize('manage', User::class);
        $id = $task->id;
        $name = $task->task_name;
        $domain = $task->domain;
        $task->delete();
        $audit->record($request->user('admin'), 'task.deleted', 'skilled_trade_task', $id, ['task_name' => $name]);

        return redirect()->route('admin.tasks', ['domain' => $domain])->with('status', 'Task dihapus.');
    }

    private function validateTask(Request $request): array
    {
        $data = $request->validate([
            'domain' => ['required', Rule::in(array_keys(SkilledTradeTask::DOMAINS))],
            'task_name' => 'required|string|max:120',
            'category' => 'required|string|max:120',
            'description' => 'nullable|string|max:2000',
            'team_name' => 'nullable|string|max:120',
            'estimated_minutes' => 'required|integer|min:1|max:240',
            'max_duration_minutes' => 'required|integer|gte:estimated_minutes|max:480',
            'video_preview_url' => 'nullable|url|max:500',
            'steps_text' => 'required|string|max:5000',
            'donts_text' => 'required|string|max:5000',
            'sort_order' => 'nullable|integer|min:0|max:9999',
            'active' => 'sometimes|boolean',
        ], [
            'domain.required' => 'Pilih grup task (Household atau Industrial).',
            'task_name.required' => 'Isi judul task.',
            'category.required' => 'Pilih kategori task.',
            'max_duration_minutes.gte' => 'Durasi maksimal harus lebih besar atau sama dengan estimasi durasi.',
            'steps_text.required' => 'Isi minimal satu langkah pengerjaan (SOP).',
            'donts_text.required' => 'Isi minimal satu larangan.',
        ]);

        $steps = $this->linesToArray($data['steps_text']);
        $donts = $this->linesToArray($data['donts_text']);
        abort_if($steps === [] || $donts === [], 422, 'Langkah dan larangan tidak boleh kosong.');

        return [
            'domain' => $data['domain'],
            'task_name' => trim($data['task_name']),
            'category' => trim($data['category']),
            'description' => isset($data['description']) ? trim($data['description']) : null,
            'team_name' => ! empty($data['team_name']) ? trim($data['team_name']) : 'Pilot 1618 · KameraKita AI',
            'estimated_minutes' => (int) $data['estimated_minutes'],
            'max_duration_minutes' => (int) $data['max_duration_minutes'],
            'video_preview_url' => ! empty($data['video_preview_url']) ? trim($data['video_preview_url']) : null,
            'steps' => $steps,
            'donts' => $donts,
            'sort_order' => (int) ($data['sort_order'] ?? 0),
            'active' => $request->boolean('active', true),
        ];
    }

    private function linesToArray(string $text): array
    {
        return array_values(array_filter(
            array_map('trim', preg_split('/\r\n|\r|\n/', $text) ?: []),
            fn (string $line): bool => $line !== ''
        ));
    }
}
