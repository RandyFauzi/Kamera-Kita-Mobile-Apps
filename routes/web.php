<?php

use App\Http\Controllers\AdminAuditController;
use App\Http\Controllers\AdminClipController;
use App\Http\Controllers\AdminContributorController;
use App\Http\Controllers\AdminSessionController;
use App\Http\Controllers\AdminSupportController;
use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return redirect()->route('admin.login');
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
        Route::get('rekaman/{clip}', [AdminClipController::class, 'show'])->whereNumber('clip')->name('clips.show');
        Route::get('rekaman/{clip}/revisi/{hash}/zip', [AdminClipController::class, 'bundle'])
            ->whereNumber('clip')->where('hash', '[a-f0-9]{64}')->name('clips.bundle');
        Route::get('rekaman/{clip}/revisi/{hash}/artefak/{artifact}', [AdminClipController::class, 'artifact'])
            ->whereNumber('clip')->where('hash', '[a-f0-9]{64}')->where('artifact', '[a-z0-9.]+')->name('clips.artifact');
        Route::post('rekaman/{clip}/revisi/{hash}/qc', [AdminClipController::class, 'review'])
            ->whereNumber('clip')->where('hash', '[a-f0-9]{64}')->name('clips.review');
        Route::get('kontributor', [AdminContributorController::class, 'index'])->name('contributors');
        Route::post('kontributor', [AdminContributorController::class, 'store'])->name('contributors.store');
        Route::patch('kontributor/{user}', [AdminContributorController::class, 'update'])->whereNumber('user')->name('contributors.update');
        Route::get('dukungan', [AdminSupportController::class, 'index'])->name('support');
        Route::post('dukungan/{user}', [AdminSupportController::class, 'reply'])->whereNumber('user')->name('support.reply');
        Route::get('audit', [AdminAuditController::class, 'index'])->name('audit');
    });
});
