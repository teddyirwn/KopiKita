<?php

use App\Http\Controllers\Api\V1\Admin\CategoryController;
use App\Http\Controllers\Api\V1\Admin\MenuController;
use App\Http\Controllers\Api\V1\Admin\OrderController as AdminOrderController;
use App\Http\Controllers\Api\V1\Admin\OutletController;
use App\Http\Controllers\Api\V1\Admin\UserController;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\CatalogController;
use App\Http\Controllers\Api\V1\DeviceTokenController;
use App\Http\Controllers\Api\V1\OrderController;
use App\Http\Controllers\Api\V1\PasswordResetController;
use App\Http\Controllers\Api\V1\ProfileController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    // Endpoint Publik
    Route::post('/auth/register', [AuthController::class, 'register']);
    Route::post('/auth/login', [AuthController::class, 'login'])->middleware('throttle:10,1');
    Route::post('/auth/forgot-password', [PasswordResetController::class, 'forgot'])
        ->middleware('throttle:forgot-password');
    Route::post('/auth/reset-password', [PasswordResetController::class, 'reset'])
        ->middleware('throttle:reset-password');

    // Katalog Publik
    Route::get('/outlets', [CatalogController::class, 'outlets']);
    Route::get('/categories', [CatalogController::class, 'categories']);
    Route::get('/outlets/{outletId}/menus', [CatalogController::class, 'outletMenus']);

    // Terautentikasi
    Route::middleware('auth:sanctum')->group(function () {
        Route::post('/auth/logout', [AuthController::class, 'logout']);
        Route::get('/auth/me', [AuthController::class, 'me']);

        // API-10: pengaturan akun (semua role)
        Route::put('/profile', [ProfileController::class, 'update']);
        Route::post('/profile/photo', [ProfileController::class, 'uploadPhoto'])
            ->middleware('throttle:profile-photo');
        Route::delete('/profile/photo', [ProfileController::class, 'deletePhoto']);
        Route::put('/profile/password', [ProfileController::class, 'updatePassword'])
            ->middleware('throttle:profile-password');

        //  Pelanggan
        Route::middleware('role:customer')->group(function () {
            Route::get('/orders', [OrderController::class, 'index']);
            Route::post('/orders', [OrderController::class, 'store']);
            Route::get('/orders/{orderId}', [OrderController::class, 'show']);
            Route::post('/orders/{orderId}/cancel', [OrderController::class, 'cancel']);

            // API-12: manajemen FCM device token (khusus customer)
            Route::post('/device-tokens', [DeviceTokenController::class, 'store']);
            Route::delete('/device-tokens', [DeviceTokenController::class, 'destroy']);
        });

        // Grup Operasional Web (barista & admin)
        Route::prefix('admin')->middleware(['role:barista,admin', 'outlet.access'])->group(function () {

            // API-09: riwayat & detail harus didaftarkan SEBELUM route {outletId} di bawah agar tidak tertangkap {orderId}
            Route::get('/orders/history', [AdminOrderController::class, 'history']);
            Route::get('/orders/{orderId}', [AdminOrderController::class, 'show']);

            Route::get('/outlets/{outletId}/orders', [AdminOrderController::class, 'index']);
            Route::patch('/outlets/{outletId}/orders/{orderId}/status', [AdminOrderController::class, 'updateStatus']);

            // BR-04: Toggle stok per outlet
            Route::patch('/outlets/{outletId}/menus/{menuId}/availability', [MenuController::class, 'updateAvailability']);

            // Route ADMIN
            Route::middleware('role:admin')->group(function () {
                Route::post('/menus', [MenuController::class, 'store']);
                // Update dengan file wajib POST + _method=PUT (method spoofing):
                // PHP tidak mengurai multipart pada method PUT mentah.
                Route::put('/menus/{menuId}', [MenuController::class, 'update']);
                Route::delete('/menus/{menuId}', [MenuController::class, 'destroy']);

                Route::get('/outlets', [OutletController::class, 'index']);
                Route::get('/outlets/{outletId}', [OutletController::class, 'show']);
                Route::post('/outlets', [OutletController::class, 'store']);
                Route::put('/outlets/{outletId}', [OutletController::class, 'update']);
                Route::delete('/outlets/{outletId}', [OutletController::class, 'destroy']);

                Route::post('/categories', [CategoryController::class, 'store']);
                Route::put('/categories/{categoryId}', [CategoryController::class, 'update']);
                Route::delete('/categories/{categoryId}', [CategoryController::class, 'destroy']);

                Route::get('/users', [UserController::class, 'index']);
                Route::get('/users/{userId}', [UserController::class, 'show']);
                Route::post('/users', [UserController::class, 'store']);
                Route::put('/users/{userId}', [UserController::class, 'update']);
                Route::delete('/users/{userId}', [UserController::class, 'destroy']);
            });
        });
    });
});
