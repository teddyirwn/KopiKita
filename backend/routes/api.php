<?php

use App\Http\Controllers\Api\V1\Admin\MenuController;
use App\Http\Controllers\Api\V1\Admin\OrderController as AdminOrderController;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\CatalogController;
use App\Http\Controllers\Api\V1\OrderController;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    // Endpoint Publik 
    Route::post('/auth/register', [AuthController::class, 'register']);
    Route::post('/auth/login', [AuthController::class, 'login'])->middleware('throttle:10,1');

    

    // Katalog Publik
    Route::get('/outlets', [CatalogContmroller::class, 'outlets']);
    Route::get('/categories', [CatalogController::class, 'categories']);
    Route::get('/outlets/{outletId}/menus', [CatalogController::class, 'outletMenus']);

    // Terautentikasi
    Route::middleware('auth:sanctum')->group(function () {
        Route::post('/auth/logout', [AuthController::class, 'logout']);
        Route::get('/auth/me', [AuthController::class, 'me']);

        //  Pelanggan 
        Route::middleware('role:customer')->group(function () {
            Route::get('/orders', [OrderController::class, 'index']);
            Route::post('/orders', [OrderController::class, 'store']);
            Route::get('/orders/{orderId}', [OrderController::class, 'show']);
            Route::post('/orders/{orderId}/cancel', [OrderController::class, 'cancel']);
        });

        // Grup Operasional Web (barista & admin)
        Route::prefix('admin')->middleware(['role:barista,admin', 'outlet.access'])->group(function () {

            Route::get('/outlets/{outletId}/orders', [AdminOrderController::class, 'index']);
            Route::patch('/outlets/{outletId}/orders/{orderId}/status', [AdminOrderController::class, 'updateStatus']);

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