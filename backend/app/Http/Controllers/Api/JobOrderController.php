<?php

namespace App\Http\Controllers\Api;

use App\Domain\DomainRuleException;
use App\Domain\Weight;
use App\Http\Controllers\Controller;
use App\Http\Resources\TransactionResource;
use App\Models\JobOrder;
use Illuminate\Http\Request;

/** Customer orders with an upfront wastage agreement and wedding-deadline risk. */
class JobOrderController extends Controller
{
    public function index(Request $request)
    {
        $user = $request->user();
        $q = JobOrder::with(['jeweller', 'karigar'])
            ->where($user->isJeweller() ? 'jeweller_id' : 'karigar_id', $user->id);
        if ($request->filled('status')) {
            $q->whereIn('status', explode(',', (string) $request->input('status')));
        }
        if ($request->filled('partner_id')) {
            $q->where($user->isJeweller() ? 'karigar_id' : 'jeweller_id', $request->integer('partner_id'));
        }
        $jobs = $q->orderByRaw('due_date IS NULL')->orderBy('due_date')->limit(200)->get()->map->toApi();

        if ($request->filled('risk')) {
            $levels = explode(',', (string) $request->input('risk'));
            $jobs = $jobs->filter(fn ($j) => in_array($j['risk']['level'], $levels, true))->values();
        }

        return ['data' => $jobs];
    }

    public function store(Request $request)
    {
        $user = $request->user();
        if (!$user->isJeweller()) {
            abort(403, 'Only jewellers create customer orders.');
        }
        $data = $request->validate([
            'karigar_id' => 'required|integer',
            'customer_name' => 'required|string|max:80',
            'customer_phone' => 'nullable|string|max:20',
            'item_description' => 'required|string|max:160',
            'occasion' => 'nullable|string|max:40',
            'due_date' => 'nullable|date',
            'agreed_wastage_percent' => 'required|numeric|min:0|max:20',
            'expected_weight_g' => 'nullable|numeric|min:0',
        ]);
        if (!$user->isLinkedWith((int) $data['karigar_id'])) {
            throw new DomainRuleException('Choose one of your karigars.');
        }
        $job = JobOrder::create([
            'code' => 'TMP-' . uniqid(),
            'jeweller_id' => $user->id,
            'karigar_id' => $data['karigar_id'],
            'customer_name' => $data['customer_name'],
            'customer_phone' => $data['customer_phone'] ?? null,
            'item_description' => $data['item_description'],
            'occasion' => $data['occasion'] ?? null,
            'due_date' => $data['due_date'] ?? null,
            'agreed_wastage_percent' => $data['agreed_wastage_percent'],
            'expected_weight_mg' => isset($data['expected_weight_g']) ? Weight::gramsToMg($data['expected_weight_g']) : null,
            'status' => 'open',
        ]);
        $job->update(['code' => sprintf('JOB-%05d', $job->id)]);

        return response()->json(['data' => $job->fresh(['jeweller', 'karigar'])->toApi()], 201);
    }

    public function show(Request $request, JobOrder $job)
    {
        $this->authorizeView($request, $job);
        $tx = $job->transactions()->with(['jeweller', 'karigar', 'jobOrder', 'amendments'])
            ->where(fn ($q) => $q->where('status', '!=', 'draft')->orWhere('created_by', $request->user()->id))
            ->orderByDesc('id')->get();

        return ['data' => $job->load(['jeweller', 'karigar'])->toApi() + [
            'transactions' => TransactionResource::collection($tx)->resolve($request),
        ]];
    }

    public function updateStatus(Request $request, JobOrder $job)
    {
        $this->authorizeView($request, $job);
        if ($request->user()->id !== $job->jeweller_id) {
            abort(403, 'Only the jeweller can close an order.');
        }
        $data = $request->validate(['status' => 'required|in:open,completed,cancelled']);
        $job->update([
            'status' => $data['status'],
            'completed_at' => $data['status'] === 'completed' ? now() : null,
        ]);

        return ['data' => $job->fresh(['jeweller', 'karigar'])->toApi()];
    }

    private function authorizeView(Request $request, JobOrder $job): void
    {
        $uid = $request->user()->id;
        if ($uid !== $job->jeweller_id && $uid !== $job->karigar_id) {
            abort(403);
        }
    }
}
