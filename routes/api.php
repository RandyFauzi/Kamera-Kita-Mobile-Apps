<?php

use App\Http\Controllers\MobileAuthController;
use App\Http\Controllers\SkilledTradeClipController;
use Illuminate\Support\Facades\Route;

Route::prefix('mobile')->group(function (): void {
    Route::post('login', [MobileAuthController::class, 'login'])->middleware('throttle:5,1');
    Route::middleware(['auth:sanctum', 'mobile.active', 'throttle:60,1'])->group(function (): void {
        Route::get('me', [MobileAuthController::class, 'me']);
        Route::post('logout', [MobileAuthController::class, 'logout']);
        Route::post('skilled-trade/clips', [SkilledTradeClipController::class, 'store']);
        Route::post('skilled-trade/clips/narrated', [SkilledTradeClipController::class, 'store'])->name('mobile.clips.narrated');
        Route::get('skilled-trade/clips/{clip}', [SkilledTradeClipController::class, 'show'])->whereUuid('clip');
    });
});
