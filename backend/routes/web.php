<?php

use App\Http\Controllers\Admin\AlertController;
use App\Http\Controllers\Admin\RoadController;
use App\Http\Controllers\Admin\SensorController;
use App\Http\Controllers\Admin\UserController;
use App\Http\Controllers\LoginController;
use App\Http\Controllers\PageController;
use App\Http\Controllers\RoadReportController;
use App\Http\Controllers\WorkspaceController;
use Illuminate\Support\Facades\Route;

Route::controller(PageController::class)->group(function () {
    Route::get('/', 'home')->name('home');
    Route::get('/dashboard', 'dashboard')->name('dashboard');
    Route::get('/map', 'map')->name('map');
    Route::get('/alerts', 'alerts')->name('alerts');
    Route::get('/sensors/{sensor}', 'sensor')->whereNumber('sensor')->name('sensors.show');
    Route::get('/roads/{road}', 'road')->whereNumber('road')->name('roads.show');
});

Route::middleware('guest')->group(function () {
    Route::get('/login', [LoginController::class, 'create'])->name('login');
    Route::post('/login', [LoginController::class, 'store'])->middleware('throttle:login');
});

Route::middleware('auth')->group(function () {
    Route::post('/logout', [LoginController::class, 'destroy'])->name('logout');
    Route::get('/staff', [WorkspaceController::class, 'staff'])->middleware('role:staff,admin')->name('staff.home');
    Route::post('/roads/{road}/reports', [RoadReportController::class, 'store'])->middleware('role:staff,admin')->name('roads.report');

    Route::middleware('role:admin')->prefix('admin')->name('admin.')->group(function () {
        Route::get('/', [WorkspaceController::class, 'admin'])->name('home');
        Route::put('thresholds/default', [SensorController::class, 'defaultThreshold'])->name('thresholds.default');
        Route::post('sensors/{sensor}/key', [SensorController::class, 'key'])->name('sensors.key');
        Route::post('sensors/{sensor}/import', [SensorController::class, 'import'])->middleware('throttle:10,1')->name('sensors.import');
        Route::resource('sensors', SensorController::class)->except(['show', 'destroy']);
        Route::post('roads/follow-streets', [RoadController::class, 'followStreets'])->middleware('throttle:20,1')->name('roads.follow');
        Route::post('roads/{road}/alternatives', [RoadController::class, 'addAlternative'])->name('alternatives.store');
        Route::post('alternatives/{route}/verify', [RoadController::class, 'verifyAlternative'])->name('alternatives.verify');
        Route::delete('alternatives/{route}', [RoadController::class, 'deleteAlternative'])->name('alternatives.destroy');
        Route::resource('roads', RoadController::class)->except(['show']);
        Route::get('alerts', [AlertController::class, 'index'])->name('alerts.index');
        Route::post('alerts', [AlertController::class, 'store'])->name('alerts.store');
        Route::post('alerts/{alert}/resolve', [AlertController::class, 'resolve'])->name('alerts.resolve');
        Route::resource('users', UserController::class)->except(['show', 'destroy']);
    });
});
