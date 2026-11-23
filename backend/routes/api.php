<?php

use App\Http\Controllers\Api\V1\Admin\MenuController;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\CatalogController;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    // Endpoint Publik (Rate limit login maks 10 percobaan/menit sesuai NFR 9.3)
    Route::post('/auth/register', [AuthController::class, 'register']);
    Route::post('/auth/login', [AuthController::class, 'login'])->middleware('throttle:10,1');

    

    // Katalog Publik
    Route::get('/outlets', [CatalogController::class, 'outlets']);
    Route::get('/categories', [CatalogController::class, 'categories']);
    Route::get('/outlets/{outletId}/menus', [CatalogController::class, 'outletMenus']);

    // Terautentikasi
    Route::middleware('auth:sanctum')->group(function () {
        Route::post('/auth/logout', [AuthController::class, 'logout']);
        Route::get('/auth/me', [AuthController::class, 'me']);

        // Grup Pelanggan -> diisi pada Issue [API-05]
        Route::middleware('role:customer')->group(function () {
            //
        });

        // Grup Operasional Web (barista & admin)
        Route::prefix('admin')->middleware(['role:barista,admin', 'outlet.access'])->group(function () {
            // BR-04: Toggle stok per outlet
            Route::patch('/outlets/{outletId}/menus/{menuId}/availability', [MenuController::class, 'updateAvailability']);

            // BR-05: CRUD Master Menu (Khusus Admin)
            Route::middleware('role:admin')->group(function () {
                Route::post('/menus', [MenuController::class, 'store']);
                Route::put('/menus/{menuId}', [MenuController::class, 'update']);
                Route::delete('/menus/{menuId}', [MenuController::class, 'destroy']);
            });
        });
    });
});