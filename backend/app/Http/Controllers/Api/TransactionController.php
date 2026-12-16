<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\TransactionResource;
use App\Models\GoldTransaction;
use App\Services\LedgerService;
use Illuminate\Http\Request;

class TransactionController extends Controller
{
    public function __construct(private LedgerService $ledger)
    {
    }

    public function index(Request $request)
    {
        $user = $request->user();
        $own = $user->isJeweller() ? 'jeweller_id' : 'karigar_id';
        $partner = $user->isJeweller() ? 'karigar_id' : 'jeweller_id';

        $q = GoldTransaction::with(['jeweller', 'karigar', 'jobOrder', 'amendments' => fn ($a) => $a->where('status', 'pending')])
            ->where($own, $user->id)
            ->where(fn ($w) => $w->where('status', '!=', 'draft')->orWhere('created_by', $user->id));

        if ($request->filled('status')) {
            $q->whereIn('status', explode(',', (string) $request->input('status')));
        }
        if ($request->filled('type')) {
            $q->whereIn('type', explode(',', (string) $request->input('type')));
        }
        if ($request->filled('partner_id')) {
            $q->where($partner, $request->integer('partner_id'));
        }
        if ($request->filled('job_order_id')) {
            $q->where('job_order_id', $request->integer('job_order_id'));
        }
        if ($request->boolean('needs_my_action')) {
            $q->where('status', 'pending')->where('created_by', '!=', $user->id);
        }
        if ($request->filled('q')) {
            $q->where('code', 'like', '%' . $request->string('q') . '%');
        }

        $limit = min(200, max(1, $request->integer('limit', 50)));

        return TransactionResource::collection($q->orderByDesc('id')->limit($limit)->get());
    }

    public function store(Request $request)
    {
        $data = $request->validate([
            'type' => 'required|in:issue,return',
            'karigar_id' => 'nullable|integer',
            'jeweller_id' => 'nullable|integer',
            'job_order_id' => 'nullable|integer',
            'gross_weight_g' => 'required|numeric|gt:0',
            'purity' => 'required',
            'wastage_g' => 'nullable|numeric|min:0',
            'notes' => 'nullable|string|max:500',
            'source' => 'nullable|in:manual,voice,image,scan,sync',
            'client_uuid' => 'nullable|uuid',
            'submit' => 'nullable|boolean',
        ]);
        $tx = $this->ledger->create($request->user(), $data);

        return (new TransactionResource($tx))->response()->setStatusCode(201);
    }

    public function show(Request $request, GoldTransaction $transaction)
    {
        $this->authorizeView($request, $transaction);

        return new TransactionResource($transaction->load(['jeweller', 'karigar', 'jobOrder']));
    }

    public function update(Request $request, GoldTransaction $transaction)
    {
        $data = $request->validate([
            'job_order_id' => 'nullable|integer',
            'gross_weight_g' => 'nullable|numeric|gt:0',
            'purity' => 'nullable',
            'wastage_g' => 'nullable|numeric|min:0',
            'notes' => 'nullable|string|max:500',
        ]);

        return new TransactionResource($this->ledger->update($request->user(), $transaction, $data));
    }

    public function destroy(Request $request, GoldTransaction $transaction)
    {
        $this->ledger->deleteDraft($request->user(), $transaction);

        return ['ok' => true];
    }

    public function submit(Request $request, GoldTransaction $transaction)
    {
        return new TransactionResource($this->ledger->submit($request->user(), $transaction));
    }

    public function withdraw(Request $request, GoldTransaction $transaction)
    {
        return new TransactionResource($this->ledger->withdraw($request->user(), $transaction));
    }

    public function approve(Request $request, GoldTransaction $transaction)
    {
        return new TransactionResource($this->ledger->approve($request->user(), $transaction));
    }

    public function reject(Request $request, GoldTransaction $transaction)
    {
        $data = $request->validate(['reason' => 'required|string|max:250']);

        return new TransactionResource($this->ledger->reject($request->user(), $transaction, $data['reason']));
    }

    /** Look up a transaction from its scanned QR challan. */
    public function scan(Request $request, string $token)
    {
        $parts = explode('|', $token);
        $token = end($parts); // accept the full "CLEARKARAT|code|token" payload or just the token
        $tx = GoldTransaction::where('qr_token', $token)->firstOrFail();
        $this->authorizeView($request, $tx);

        return new TransactionResource($tx->load(['jeweller', 'karigar', 'jobOrder']));
    }

    private function authorizeView(Request $request, GoldTransaction $tx): void
    {
        $user = $request->user();
        if (!$tx->isParty($user)) {
            abort(403, 'You are not a party to this transaction.');
        }
        if ($tx->status->value === 'draft' && $tx->created_by !== $user->id) {
            abort(404);
        }
    }
}
