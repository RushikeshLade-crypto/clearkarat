<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AmendmentRequest;
use App\Models\GoldTransaction;
use App\Services\LedgerService;
use Illuminate\Http\Request;

class AmendmentController extends Controller
{
    public function __construct(private LedgerService $ledger)
    {
    }

    public function index(Request $request)
    {
        $user = $request->user();
        $own = $user->isJeweller() ? 'jeweller_id' : 'karigar_id';
        $q = AmendmentRequest::with(['transaction', 'requester'])
            ->whereHas('transaction', fn ($t) => $t->where($own, $user->id));
        if ($request->filled('status')) {
            $q->where('status', (string) $request->input('status'));
        }
        if ($request->boolean('needs_my_action')) {
            $q->where('status', 'pending')->where('requested_by', '!=', $user->id);
        }

        return ['data' => $q->orderByDesc('id')->limit(100)->get()->map(fn ($a) => $a->toApi($user))->values()];
    }

    public function store(Request $request, GoldTransaction $transaction)
    {
        $data = $request->validate([
            'reason' => 'required|string|max:250',
            'gross_weight_g' => 'nullable|numeric|gt:0',
            'purity' => 'nullable',
            'wastage_g' => 'nullable|numeric|min:0',
            'notes' => 'nullable|string|max:500',
        ]);
        $am = $this->ledger->requestAmendment($request->user(), $transaction, $data);

        return response()->json(['data' => $am->load(['transaction', 'requester'])->toApi($request->user())], 201);
    }

    public function approve(Request $request, AmendmentRequest $amendment)
    {
        $am = $this->ledger->approveAmendment($request->user(), $amendment);

        return ['data' => $am->load(['transaction', 'requester'])->toApi($request->user())];
    }

    public function reject(Request $request, AmendmentRequest $amendment)
    {
        $data = $request->validate(['reason' => 'required|string|max:250']);
        $am = $this->ledger->rejectAmendment($request->user(), $amendment, $data['reason']);

        return ['data' => $am->load(['transaction', 'requester'])->toApi($request->user())];
    }
}
