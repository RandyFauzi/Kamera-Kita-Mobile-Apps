<?php

use App\Http\Controllers\AdminAccountController;
use App\Http\Controllers\AdminAuditController;
use App\Http\Controllers\AdminClipController;
use App\Http\Controllers\AdminContributorController;
use App\Http\Controllers\AdminSessionController;
use App\Http\Controllers\AdminSupportController;
use App\Http\Controllers\AdminTaskController;
use App\Http\Controllers\PublicAgentController;
use App\Http\Controllers\PublicTrialController;
use Illuminate\Support\Facades\Route;

Route::get('/', [PublicAgentController::class, 'home'])->name('home');
Route::get('/about', [PublicAgentController::class, 'about'])->name('public.about');
Route::get('/sitemap.xml', [PublicAgentController::class, 'sitemap'])->name('public.sitemap');
Route::get('/llms.txt', [PublicAgentController::class, 'llmsTxt'])->name('public.llms');
Route::get('/.well-known/mcp/server-card.json', [PublicAgentController::class, 'serverCard'])->name('public.mcp-card');

Route::prefix('trial')->name('trial.')->group(function (): void {
    Route::get('/', [PublicTrialController::class, 'index'])->middleware('throttle:60,1')->name('index');
    Route::get('/{uuid}', [PublicTrialController::class, 'show'])->whereUuid('uuid')->middleware('throttle:60,1')->name('show');
    Route::get('/{uuid}/artifact/{artifact}', [PublicTrialController::class, 'artifact'])
        ->whereUuid('uuid')
        ->where('artifact', 'original|narration|imu|frame_timestamps|metadata|manifest|inspection|review')
        ->middleware('throttle:40,1')
        ->name('artifact');
    Route::get('/{uuid}/zip', [PublicTrialController::class, 'bundle'])
        ->whereUuid('uuid')
        ->middleware('throttle:20,1')
        ->name('bundle');
});

Route::prefix('admin')->name('admin.')->group(function (): void {
    Route::get('login', [AdminSessionController::class, 'create'])->name('login');
    Route::post('login', [AdminSessionController::class, 'store'])->middleware('throttle:30,1')->name('login.store');

    Route::middleware(['auth:admin', 'cache.headers:private;no_store'])->group(function (): void {
        Route::post('logout', [AdminSessionController::class, 'destroy'])->name('logout');
        Route::get('/', [AdminClipController::class, 'home'])->name('home');
        Route::get('rekaman', [AdminClipController::class, 'index'])->name('clips');
        Route::get('rekaman/export', [AdminClipController::class, 'export'])->name('clips.export');
        Route::post('rekaman/bulk-qc', [AdminClipController::class, 'bulkReview'])->name('clips.bulk-review');
        Route::post('rekaman/bulk-delete', [AdminClipController::class, 'bulkDestroy'])->name('clips.bulk-delete');
        Route::get('rekaman/{clip}', [AdminClipController::class, 'show'])->whereNumber('clip')->name('clips.show');
        Route::delete('rekaman/{clip}', [AdminClipController::class, 'destroy'])->whereNumber('clip')->name('clips.destroy');
        Route::get('rekaman/{clip}/revisi/{hash}/zip', [AdminClipController::class, 'bundle'])
            ->whereNumber('clip')->where('hash', '[a-f0-9]{64}')->name('clips.bundle');
        Route::get('rekaman/{clip}/revisi/{hash}/sertifikat', [AdminClipController::class, 'certificate'])
            ->whereNumber('clip')->where('hash', '[a-f0-9]{64}')->name('clips.certificate');
        Route::get('rekaman/{clip}/revisi/{hash}/artefak/{artifact}', [AdminClipController::class, 'artifact'])
            ->whereNumber('clip')->where('hash', '[a-f0-9]{64}')->where('artifact', '[a-z0-9.]+')->name('clips.artifact');
        Route::post('rekaman/{clip}/revisi/{hash}/qc', [AdminClipController::class, 'review'])
            ->whereNumber('clip')->where('hash', '[a-f0-9]{64}')->name('clips.review');
        Route::get('kontributor', [AdminContributorController::class, 'index'])->name('contributors');
        Route::post('kontributor', [AdminContributorController::class, 'store'])->name('contributors.store');
        Route::patch('kontributor/{user}', [AdminContributorController::class, 'update'])->whereNumber('user')->name('contributors.update');
        Route::get('tugas', [AdminTaskController::class, 'index'])->name('tasks');
        Route::post('tugas', [AdminTaskController::class, 'store'])->name('tasks.store');
        Route::get('tugas/{task}/edit', [AdminTaskController::class, 'edit'])->whereNumber('task')->name('tasks.edit');
        Route::put('tugas/{task}', [AdminTaskController::class, 'update'])->whereNumber('task')->name('tasks.update');
        Route::patch('tugas/{task}/toggle', [AdminTaskController::class, 'toggle'])->whereNumber('task')->name('tasks.toggle');
        Route::delete('tugas/{task}', [AdminTaskController::class, 'destroy'])->whereNumber('task')->name('tasks.destroy');
        Route::get('dukungan', [AdminSupportController::class, 'index'])->name('support');
        Route::post('dukungan/{user}', [AdminSupportController::class, 'reply'])->whereNumber('user')->name('support.reply');
        Route::get('admin-akun', [AdminAccountController::class, 'index'])->name('admins');
        Route::post('admin-akun', [AdminAccountController::class, 'store'])->name('admins.store');
        Route::put('admin-akun/{adminUser}', [AdminAccountController::class, 'update'])->whereNumber('adminUser')->name('admins.update');
        Route::delete('admin-akun/{adminUser}', [AdminAccountController::class, 'destroy'])->whereNumber('adminUser')->name('admins.destroy');
        Route::get('audit', [AdminAuditController::class, 'index'])->name('audit');
    });
});
