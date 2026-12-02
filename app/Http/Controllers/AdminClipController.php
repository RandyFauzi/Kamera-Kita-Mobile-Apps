<?php

namespace App\Http\Controllers;

use App\Models\Clip;
use App\Models\QcReview;
use App\Services\AdminAudit;
use App\Services\ClipArchive;
use Carbon\CarbonImmutable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;
use Illuminate\View\View;
use JsonException;
use RuntimeException;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

class AdminClipController extends Controller
{
    public function home(): View
    {
        Gate::authorize('viewAny', Clip::class);

        $counts = DB::query()->fromSub($this->activeClips()->toBase(), 'queue')
            ->selectRaw('qc_status, count(*) as total')->groupBy('qc_status')->pluck('total', 'qc_status');
        $clips = $this->activeClips()->whereNull('qc_reviews.id')->latest('clips.received_at')->orderByDesc('clips.id')->limit(5)->get();

        $recentReviews = QcReview::query()
            ->join('clip_revisions', 'clip_revisions.id', '=', 'qc_reviews.clip_revision_id')
            ->select('qc_reviews.*', 'clip_revisions.clip_id', 'clip_revisions.hash', 'clip_revisions.task_name')
            ->latest('qc_reviews.id')->limit(5)->get();

        return view('admin.home', compact('counts', 'clips', 'recentReviews'));
    }

    public function index(Request $request): View
    {
        Gate::authorize('viewAny', Clip::class);
        $filters = $request->validate([
            'q' => 'nullable|string|max:120',
            'status' => ['nullable', Rule::in(array_keys(QcReview::LABELS))],
            'narrated' => 'nullable|in:0,1',
            'date' => 'nullable|date_format:Y-m-d',
        ]);

        $query = $this->activeClips();
        if (! empty($filters['q'])) {
            $term = '%'.strtr(mb_strtolower($filters['q']), ['!' => '!!', '%' => '!%', '_' => '!_']).'%';
            $query->where(function (Builder $search) use ($term): void {
                $search->whereRaw("lower(clip_revisions.task_name) like ? escape '!'", [$term])
                    ->orWhereRaw("lower(clips.uuid) like ? escape '!'", [$term])
                    ->orWhereHas('owner', fn (Builder $owner) => $owner
                        ->whereRaw("lower(name) like ? escape '!'", [$term])
                        ->orWhereRaw("lower(email) like ? escape '!'", [$term]));
            });
        }
        if (! empty($filters['status'])) {
            $filters['status'] === 'pending'
                ? $query->whereNull('qc_reviews.id')
                : $query->where('qc_reviews.decision', $filters['status']);
        }
        if (isset($filters['narrated'])) {
            $query->where('clip_revisions.narrated', (bool) $filters['narrated']);
        }
        if (! empty($filters['date'])) {
            $day = CarbonImmutable::parse($filters['date'], 'Asia/Makassar')->startOfDay();
            $query->where('clips.received_at', '>=', $day->utc())->where('clips.received_at', '<', $day->addDay()->utc());
        }

        $clips = $query->latest('clips.received_at')->orderByDesc('clips.id')->paginate(20)->withQueryString();

        return view('admin.clips', compact('clips', 'filters'));
    }

    public function show(Request $request, Clip $clip, ClipArchive $archive): View
    {
        Gate::authorize('view', $clip);
        $requested = $request->validate(['revisi' => 'nullable|regex:/\A[a-f0-9]{64}\z/']);
        $revisions = $clip->revisions()->orderByDesc('id')->get();
        $revision = $revisions->firstWhere('hash', $requested['revisi'] ?? $clip->active_hash);
        abort_if($revision === null, 404);
        $history = QcReview::where('clip_revision_id', $revision->id)->with('reviewer')->latest('id')->paginate(10, pageName: 'riwayat')->withQueryString();
        $base = $archive->base($clip->user_id, $clip->uuid);
        $documents = [];
        foreach (['metadata', 'inspection', 'review'] as $name) {
            try {
                $documents[$name] = $archive->json($base, "revisions/{$revision->hash}/$name.json");
            } catch (JsonException|RuntimeException) {
                $documents[$name] = null;
            }
        }
        $consents = $archive->consentNames($base, $revision->hash);
        $hasImu = $archive->file($base, 'source/imu.csv') !== null;
        $hasManifest = $archive->file($base, 'source/manifest.json') !== null;
        $hasOriginal = $archive->file($base, 'source/video.mp4') !== null;
        $hasSelectedVideo = $hasOriginal;
        if ($revision->narrated) {
            try {
                $narration = $archive->narration($base, $revision->hash);
                $hasSelectedVideo = $narration !== null && $archive->file($base, $narration) !== null;
            } catch (JsonException|RuntimeException) {
                $hasSelectedVideo = false;
            }
        }
        $latest = $history->currentPage() === 1 ? $history->first() : $revision->latestReview()->first();

        return view('admin.clip', compact(
            'clip', 'revision', 'revisions', 'documents', 'consents', 'hasImu',
            'hasManifest', 'hasOriginal', 'hasSelectedVideo', 'history', 'latest'
        ));
    }

    public function artifact(Clip $clip, string $hash, string $artifact, ClipArchive $archive): BinaryFileResponse
    {
        Gate::authorize('download', $clip);
        $clip->revisions()->where('hash', $hash)->firstOrFail();
        $base = $archive->base($clip->user_id, $clip->uuid);

        try {
            $relative = match ($artifact) {
                'original' => 'source/video.mp4',
                'narration' => $archive->narration($base, $hash),
                'imu' => 'source/imu.csv',
                'manifest' => 'source/manifest.json',
                'metadata', 'inspection', 'review' => "revisions/$hash/$artifact.json",
                default => in_array($artifact, $archive->consentNames($base, $hash), true)
                    ? "revisions/$hash/consent/$artifact" : null,
            };
        } catch (JsonException|RuntimeException) {
            abort(404);
        }

        $file = $relative === null ? null : $archive->file($base, $relative);
        abort_if($file === null, 404);
        $headers = ['Cache-Control' => 'private, no-store', 'X-Content-Type-Options' => 'nosniff'];
        if (in_array($artifact, ['original', 'narration'], true)) {
            return response()->file($file, $headers + ['Content-Type' => 'video/mp4']);
        }

        return response()->download($file, basename($relative), $headers + ['Content-Type' => 'application/octet-stream']);
    }

    public function review(Request $request, Clip $clip, string $hash, AdminAudit $audit): RedirectResponse
    {
        Gate::authorize('review', $clip);
        $revision = $clip->revisions()->where('hash', $hash)->firstOrFail();
        $data = $request->validate([
            'decision' => 'required|in:approved,revision_requested,rejected',
            'reason' => 'nullable|required_if:decision,revision_requested,rejected|string|max:2000',
        ], [
            'decision.required' => 'Pilih keputusan QC.',
            'reason.required_if' => 'Isi alasan agar keputusan dapat ditindaklanjuti.',
            'reason.max' => 'Alasan maksimal 2.000 karakter.',
        ]);

        DB::transaction(function () use ($revision, $request, $data, $audit): void {
            $review = QcReview::create($data + [
                'clip_revision_id' => $revision->id,
                'admin_user_id' => $request->user('admin')->id,
                'created_at' => now(),
            ]);
            $audit->record($request->user('admin'), 'qc.recorded', 'clip_revision', $revision->id, [
                'decision' => $review->decision,
                'qc_review_id' => $review->id,
            ]);
        }, 3);

        return redirect()->route('admin.clips.show', ['clip' => $clip, 'revisi' => $hash])->with('status', 'Keputusan QC tersimpan.');
    }

    private function activeClips(): Builder
    {
        $latestReviews = QcReview::query()->selectRaw('clip_revision_id, max(id) as latest_id')->groupBy('clip_revision_id');

        return Clip::query()->with('owner')
            ->join('clip_revisions', function ($join): void {
                $join->on('clip_revisions.clip_id', '=', 'clips.id')->on('clip_revisions.hash', '=', 'clips.active_hash');
            })
            ->leftJoinSub($latestReviews, 'latest_reviews', 'latest_reviews.clip_revision_id', '=', 'clip_revisions.id')
            ->leftJoin('qc_reviews', 'qc_reviews.id', '=', 'latest_reviews.latest_id')
            ->select('clips.*', 'clip_revisions.task_name', 'clip_revisions.imu_status', 'clip_revisions.narrated')
            ->selectRaw("coalesce(qc_reviews.decision, 'pending') as qc_status");
    }
}
