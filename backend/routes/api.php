<?php

use App\Http\Controllers\MobileAuthController;
use App\Http\Controllers\MobilePreferenceController;
use App\Http\Controllers\MobileSupportController;
use App\Http\Controllers\MobileUploadController;
use App\Http\Controllers\SkilledTradeClipController;
use App\Http\Controllers\SkilledTradeTaskController;
use Illuminate\Support\Facades\Route;

Route::prefix('mobile')->group(function (): void {
    Route::post('login', [MobileAuthController::class, 'login'])->middleware('throttle:5,1');
    Route::post('auth/otp/send', [MobileAuthController::class, 'sendOtp'])->middleware('throttle:5,1');
    Route::post('auth/otp/verify', [MobileAuthController::class, 'verifyOtp'])->middleware('throttle:10,1');
    Route::get('skilled-trade/tasks', [SkilledTradeTaskController::class, 'index'])->middleware('throttle:60,1');
    Route::middleware(['auth:sanctum', 'mobile.active', 'throttle:60,1'])->group(function (): void {
        Route::get('me', [MobileAuthController::class, 'me']);
        Route::patch('me', [MobileAuthController::class, 'updateMe']);
        Route::post('logout', [MobileAuthController::class, 'logout']);
        Route::post('uploads/init', [MobileUploadController::class, 'init']);
        Route::post('uploads/{session}/part', [MobileUploadController::class, 'uploadPart'])->whereUuid('session');
        Route::post('uploads/{session}/complete', [MobileUploadController::class, 'complete'])->whereUuid('session');
        Route::get('skilled-trade/clips', [SkilledTradeClipController::class, 'index']);
        Route::post('skilled-trade/clips', [SkilledTradeClipController::class, 'store']);
        Route::post('skilled-trade/clips/narrated', [SkilledTradeClipController::class, 'store'])->name('mobile.clips.narrated');
        Route::post('skilled-trade/clips/chunks/init', [SkilledTradeClipController::class, 'initChunk']);
        Route::post('skilled-trade/clips/chunks/complete', [SkilledTradeClipController::class, 'completeChunks']);
        Route::post('skilled-trade/clips/chunks/{uploadId}', [SkilledTradeClipController::class, 'uploadChunk'])->whereUuid('uploadId');
        Route::get('skilled-trade/clips/{clip}', [SkilledTradeClipController::class, 'show'])->whereUuid('clip');
        Route::get('preferences/language', [MobilePreferenceController::class, 'showLanguage']);
        Route::patch('preferences/language', [MobilePreferenceController::class, 'updateLanguage']);
        Route::get('preferences/legal', [MobilePreferenceController::class, 'showLegal']);
        Route::patch('preferences/legal', [MobilePreferenceController::class, 'updateLegal']);
        Route::get('preferences/notifications', [MobilePreferenceController::class, 'showNotifications']);
        Route::patch('preferences/notifications', [MobilePreferenceController::class, 'updateNotifications']);
        Route::get('support/messages', [MobileSupportController::class, 'index']);
        Route::post('support/messages', [MobileSupportController::class, 'store']);
    });
});
