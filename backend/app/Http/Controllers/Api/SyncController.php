<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\TransactionResource;
use App\Models\GoldTransaction;
use App\Services\LedgerService;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;

/**
 * Offline-first sync for the mobile app.
 * push: entries recorded offline (each with a client_uuid, so retries never duplicate).
 * pull: everything that changed since the device last synced.
 */
class SyncController extends Controller
{
    public function __construct(private LedgerService $ledger)
    {
    }

    public function push(Request $request)
    {
        $data = $request->validate([
            'transactions' => 'required|array|max:100',
            'transactions.*.client_uuid' => 'required|uuid',
        ]);
        $results = [];
        foreach ($request->input('transactions') as $item) {
            $uuid = $item['client_uuid'];
            $existed = GoldTransaction::where('created_by', $request->user()->id)->where('client_uuid', $uuid)->exists();
            try {
                $tx = $this->ledger->create($request->user(), $item + ['source' => $item['source'] ?? 'sync']);
                $results[] = [
                    'client_uuid' => $uuid,
                    'result' => $existed ? 'duplicate' : 'created',
                    'transaction' => (new TransactionResource($tx))->resolve($request),
                ];
            } catch (\Throwable $e) {
                $results[] = ['client_uuid' => $uuid, 'result' => 'error', 'error' => $e->getMessage()];
            }
        }

        return ['data' => $results, 'server_time' => now()->toIso8601String()];
    }

    public function pull(Request $request)
    {
        $user = $request->user();
        $own = $user->isJeweller() ? 'jeweller_id' : 'karigar_id';
        $q = GoldTransaction::with(['jeweller', 'karigar', 'jobOrder', 'amendments' => fn ($a) => $a->where('status', 'pending')])
            ->where($own, $user->id)
            ->where(fn ($w) => $w->where('status', '!=', 'draft')->orWhere('created_by', $user->id));
        if ($request->filled('since')) {
            $q->where('updated_at', '>', Carbon::parse((string) $request->input('since'))->utc()->format('Y-m-d H:i:s'));
        }

        return [
            'data' => TransactionResource::collection($q->orderBy('updated_at')->limit(500)->get())->resolve($request),
            'server_time' => now()->toIso8601String(),
        ];
    }
}
