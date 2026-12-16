<?php

use App\Http\Controllers\Api\AiController;
use App\Http\Controllers\Api\AmendmentController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\DashboardController;
use App\Http\Controllers\Api\JobOrderController;
use App\Http\Controllers\Api\LedgerController;
use App\Http\Controllers\Api\NotificationController;
use App\Http\Controllers\Api\PartnerController;
use App\Http\Controllers\Api\ProfileController;
use App\Http\Controllers\Api\SyncController;
use App\Http\Controllers\Api\TransactionController;
use Illuminate\Support\Facades\Route;

Route::post('auth/login', [AuthController::class, 'login'])->middleware('throttle:10,1');
Route::post('auth/register', [AuthController::class, 'register'])->middleware('throttle:10,1');

Route::middleware('auth:sanctum')->group(function () {
    Route::get('me', [AuthController::class, 'show']);
    Route::patch('me', [AuthController::class, 'update']);
    Route::post('auth/logout', [AuthController::class, 'logout']);

    Route::get('dashboard', [DashboardController::class, 'index']);

    Route::get('partners', [PartnerController::class, 'index']);
    Route::post('partners', [PartnerController::class, 'store']);
    Route::get('karigars/{karigar}/profile', [ProfileController::class, 'show']);

    Route::get('jobs', [JobOrderController::class, 'index']);
    Route::post('jobs', [JobOrderController::class, 'store']);
    Route::get('jobs/{job}', [JobOrderController::class, 'show']);
    Route::patch('jobs/{job}/status', [JobOrderController::class, 'updateStatus']);

    Route::get('transactions', [TransactionController::class, 'index']);
    Route::post('transactions', [TransactionController::class, 'store']);
    Route::get('transactions/{transaction}', [TransactionController::class, 'show']);
    Route::patch('transactions/{transaction}', [TransactionController::class, 'update']);
    Route::delete('transactions/{transaction}', [TransactionController::class, 'destroy']);
    Route::post('transactions/{transaction}/submit', [TransactionController::class, 'submit']);
    Route::post('transactions/{transaction}/withdraw', [TransactionController::class, 'withdraw']);
    Route::post('transactions/{transaction}/approve', [TransactionController::class, 'approve']);
    Route::post('transactions/{transaction}/reject', [TransactionController::class, 'reject']);
    Route::post('transactions/{transaction}/amendments', [AmendmentController::class, 'store']);
    Route::get('scan/{token}', [TransactionController::class, 'scan'])->where('token', '.*');

    Route::get('amendments', [AmendmentController::class, 'index']);
    Route::post('amendments/{amendment}/approve', [AmendmentController::class, 'approve']);
    Route::post('amendments/{amendment}/reject', [AmendmentController::class, 'reject']);

    Route::get('ledger/verify', [LedgerController::class, 'verify']);
    Route::get('reconciliation', [LedgerController::class, 'reconciliation']);

    Route::post('ai/parse', [AiController::class, 'parse']);

    Route::post('sync/push', [SyncController::class, 'push']);
    Route::get('sync/pull', [SyncController::class, 'pull']);

    Route::get('notifications', [NotificationController::class, 'index']);
    Route::post('notifications/read', [NotificationController::class, 'markRead']);
});
