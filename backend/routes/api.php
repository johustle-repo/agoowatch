<?php

use App\Http\Controllers\Admin\AlertController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\DeviceReadingController;
use App\Http\Controllers\Api\PublicController;
use App\Http\Controllers\RoadReportController;
use App\Http\Controllers\WorkspaceController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    Route::middleware('throttle:api')->controller(PublicController::class)->group(function () {
        Route::get('dashboard', 'dashboard');
        Route::get('sensors', 'sensors');
        Route::get('sensors/{sensor}/readings', 'readings')->whereNumber('sensor');
        Route::get('roads', 'roads');
        Route::get('roads/{road}', 'road')->whereNumber('road');
        Route::get('alerts', 'alerts');
    });

    Route::post('auth/login', [AuthController::class, 'login'])->middleware('throttle:login');
    Route::post('device/readings', [DeviceReadingController::class, 'store'])->middleware(['throttle:device', 'device']);

    Route::middleware(['auth:sanctum', 'active', 'throttle:api'])->group(function () {
        Route::get('auth/me', [AuthController::class, 'me']);
        Route::post('auth/logout', [AuthController::class, 'logout']);
        Route::middleware('role:staff,admin')->group(function () {
            Route::get('my/reports', [WorkspaceController::class, 'myReports']);
            Route::get('roads/{road}/reports', [RoadReportController::class, 'index'])->whereNumber('road');
            Route::post('roads/{road}/reports', [RoadReportController::class, 'store'])->whereNumber('road');
        });
        Route::middleware('role:admin')->group(function () {
            Route::get('admin/overview', [WorkspaceController::class, 'overview']);
            Route::post('alerts', [AlertController::class, 'store']);
            Route::post('alerts/{alert}/resolve', [AlertController::class, 'resolve'])->whereNumber('alert');
        });
    });
});
