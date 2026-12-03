<?php

namespace App\Http\Controllers;

use App\Models\SkilledTradeTask;
use Illuminate\Http\JsonResponse;

class SkilledTradeTaskController extends Controller
{
    public function index(): JsonResponse
    {
        $tasks = SkilledTradeTask::query()
            ->where('active', true)
            ->orderBy('sort_order')
            ->orderBy('id')
            ->get()
            ->map(fn (SkilledTradeTask $task): array => $task->toMobilePayload())
            ->values();

        return response()->json(['data' => $tasks]);
    }
}
