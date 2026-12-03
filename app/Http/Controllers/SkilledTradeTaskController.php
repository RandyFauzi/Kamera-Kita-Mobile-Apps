<?php

namespace App\Http\Controllers;

use App\Models\SkilledTradeTask;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class SkilledTradeTaskController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $domain = $request->query('domain');

        $query = SkilledTradeTask::query()
            ->where('active', true)
            ->orderBy('sort_order')
            ->orderBy('id');

        if (is_string($domain) && array_key_exists($domain, SkilledTradeTask::DOMAINS)) {
            $query->where('domain', $domain);
        }

        $tasks = $query->get()
            ->map(fn (SkilledTradeTask $task): array => $task->toMobilePayload())
            ->values();

        return response()->json(['data' => $tasks]);
    }
}
