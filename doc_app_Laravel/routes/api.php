<?php

use App\Http\Controllers\AppointmentsController;
use App\Http\Controllers\DocsController;
use App\Http\Controllers\UsersController;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| API Routes
|--------------------------------------------------------------------------
|
| Here is where you can register API routes for your application. These
| routes are loaded by the RouteServiceProvider within a group which
| is assigned the "api" middleware group. Enjoy building your API!
|
*/

// public endpoints
Route::post('/login', [UsersController::class, 'login']);
Route::post('/register', [UsersController::class, 'register']);

// Public endpoint to list doctors (mobile app can call this)
Route::get('/doctors', [DocsController::class, 'doctors']);
Route::get('/doctor/{id}', [DocsController::class, 'showApi']); // single doctor details

// Protected endpoints (require auth:sanctum)
Route::middleware('auth:sanctum')->group(function () {
    Route::get('/user', [UsersController::class, 'index']);
    Route::post('/fav', [UsersController::class, 'storeFavDoc']);
    Route::post('/logout', [UsersController::class, 'logout']);
    Route::post('/book', [AppointmentsController::class, 'store']);
    Route::post('/reviews', [DocsController::class, 'store']);
    Route::get('/appointments', [AppointmentsController::class, 'index']);
    Route::post('/appointments/{id}/cancel', [AppointmentsController::class, 'cancel']);

    // mark completed (POST)
    Route::post('/appointments/{id}/complete', [AppointmentsController::class, 'complete']);

    // delete appointment (optional)
    Route::delete('/appointments/{id}', [AppointmentsController::class, 'destroy']);
});
