<?php

use App\Http\Controllers\Api\V1\AuthController;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    // Endpoint Publik (Rate limit login maks 10 percobaan/menit sesuai NFR 9.3)
    Route::post('/auth/register', [AuthController::class, 'register']);
    Route::post('/auth/login', [AuthController::class, 'login'])->middleware('throttle:10,1');

    // Endpoint Terautentikasi (Wajib Bearer Token Sanctum)
    Route::middleware('auth:sanctum')->group(function () {
        Route::post('/auth/logout', [AuthController::class, 'logout']);
        Route::get('/auth/me', [AuthController::class, 'me']);

        // Grup khusus Pelanggan (customer) -> diisi pada Issue [API-05]
        Route::middleware('role:customer')->group(function () {
            //
        });

        // Grup Operasional Web (barista & admin) -> diisi pada Issue [API-04] & [API-06]
        Route::prefix('admin')->middleware(['role:barista,admin', 'outlet.access'])->group(function () {
            // Grup khusus Admin -> diisi pada Issue [API-04]
            Route::middleware('role:admin')->group(function () {
                //
            });
        });
    });
});