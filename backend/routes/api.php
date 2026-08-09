<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\FCMController;
use App\Http\Controllers\Api\PaymentController;
use App\Http\Controllers\Api\RateController;
use App\Http\Controllers\Api\RatingController;
use App\Http\Controllers\Api\ServiceController;
use App\Http\Controllers\Api\ServiceRequestController;
use App\Http\Controllers\Api\TechnicianController;
use App\Http\Controllers\Api\UserController;
use App\Http\Controllers\Api\VehicleController;
use Illuminate\Support\Facades\Route;

Route::prefix('auth')->group(function () {
    Route::post('/register', [AuthController::class, 'register'])->middleware('throttle:5,1');
    Route::post('/login', [AuthController::class, 'login'])->middleware('throttle:5,1');
    Route::post('/forgot-password', [AuthController::class, 'forgotPassword'])->middleware('throttle:3,1');

    Route::middleware('auth:api')->group(function () {
        Route::post('/logout', [AuthController::class, 'logout']);
        Route::post('/refresh', [AuthController::class, 'refresh']);
        Route::get('/me', [AuthController::class, 'me']);
    });
});

Route::middleware('auth:api')->group(function () {
    Route::apiResource('vehicles', VehicleController::class);

    Route::get('/services', [ServiceController::class, 'index']);
    Route::get('/services/{service}', [ServiceController::class, 'show']);
    Route::post('/services', [ServiceController::class, 'store'])->middleware('role:admin');
    Route::put('/services/{service}', [ServiceController::class, 'update'])->middleware('role:admin');
    Route::delete('/services/{service}', [ServiceController::class, 'destroy'])->middleware('role:admin');

    Route::post('/requests/{serviceRequest}/accept', [ServiceRequestController::class, 'accept']);
    Route::apiResource('requests', ServiceRequestController::class)->parameters(['requests' => 'serviceRequest']);

    Route::get('/technicians', [TechnicianController::class, 'index']);
    Route::get('/technicians/nearby', [TechnicianController::class, 'nearby']);
    Route::get('/technicians/{technician}', [TechnicianController::class, 'show']);
    Route::put('/technicians/{technician}/location', [TechnicianController::class, 'updateLocation']);
    Route::put('/technicians/{technician}/status', [TechnicianController::class, 'updateStatus']);

    Route::post('/payments', [PaymentController::class, 'store']);
    Route::get('/payments/{payment}', [PaymentController::class, 'show']);

    Route::post('/ratings', [RatingController::class, 'store']);

    Route::post('/fcm/update-token', [FCMController::class, 'updateToken']);

    Route::middleware('role:admin')->group(function () {
        Route::get('/users', [UserController::class, 'index']);
        Route::put('/users/{user}/role', [UserController::class, 'updateRole']);

        Route::get('/rates', [RateController::class, 'index']);
        Route::get('/rates/{rate}', [RateController::class, 'show']);
        Route::post('/rates', [RateController::class, 'store']);
        Route::put('/rates/{rate}', [RateController::class, 'update']);
        Route::delete('/rates/{rate}', [RateController::class, 'destroy']);
        Route::post('/rates/calculate', [RateController::class, 'calculate']);
    });
})->middleware('throttle:api');

Route::post('/payments/callback', [PaymentController::class, 'callback'])->name('payments.callback');
