<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\TransactionResource;
use App\Models\AmendmentRequest;
use App\Models\GoldTransaction;
use App\Models\JobOrder;
use App\Services\LedgerService;
use Illuminate\Http\Request;

class DashboardController extends Controller
{
    public function __construct(private LedgerService $ledger)
    {
    }

    public function index(Request $request)
    {
        $user = $request->user();
        $own = $user->isJeweller() ? 'jeweller_id' : 'karigar_id';
        $partnerCol = $user->isJeweller() ? 'karigar_id' : 'jeweller_id';

        $balances = $this->ledger->balances($user);
        $partners = ($user->isJeweller() ? $user->karigars() : $user->jewellers())->get()->keyBy('id');

        $monthStart = now()->startOfMonth()->format('Y-m-d H:i:s');
        $month = GoldTransaction::where($own, $user->id)->where('status', 'approved')
            ->where('approved_at', '>=', $monthStart)->whereNull('superseded_by_id')
            ->whereIn('type', ['issue', 'return'])
            ->selectRaw('type, SUM(fine_mg) as fine, SUM(wastage_mg) as wastage, SUM(CASE WHEN wastage_mg > allowed_wastage_mg THEN 1 ELSE 0 END) as over_count')
            ->groupBy('type')->get()->keyBy(fn ($r) => $r->type->value);

        $openJobs = JobOrder::with(['jeweller', 'karigar'])->where($own, $user->id)->where('status', 'open')->get();
        $loads = $openJobs->countBy('karigar_id');
        $risky = $openJobs->map(fn ($j) => $j->toApi(false) + ['risk' => $j->risk($loads[$j->karigar_id] ?? 0)])
            ->filter(fn ($j) => in_array($j['risk']['level'], ['overdue', 'high', 'medium'], true))
            ->sortBy(fn ($j) => [array_search($j['risk']['level'], ['overdue', 'high', 'medium']), $j['risk']['days_left'] ?? 999])
            ->values();

        $recent = GoldTransaction::with(['jeweller', 'karigar', 'jobOrder', 'amendments' => fn ($a) => $a->where('status', 'pending')])
            ->where($own, $user->id)->where('status', '!=', 'draft')
            ->orderByDesc('updated_at')->limit(8)->get();

        $partnerRows = $partners->map(fn ($p) => $p->summary() + [
            'balance_g' => ($balances[$p->id] ?? 0) / 1000,
            'open_jobs' => $openJobs->where($partnerCol, $p->id)->count(),
        ])->sortByDesc('balance_g')->values();

        return ['data' => [
            'role' => $user->role,
            'gold_outstanding_g' => array_sum($balances) / 1000,
            'month' => [
                'issued_fine_g' => (int) ($month['issue']->fine ?? 0) / 1000,
                'returned_fine_g' => (int) ($month['return']->fine ?? 0) / 1000,
                'wastage_g' => (int) ($month['return']->wastage ?? 0) / 1000,
                'wastage_alerts' => (int) ($month['return']->over_count ?? 0),
            ],
            'pending' => [
                'needs_my_approval' => GoldTransaction::where($own, $user->id)->where('status', 'pending')->where('created_by', '!=', $user->id)->count(),
                'waiting_for_partner' => GoldTransaction::where($own, $user->id)->where('status', 'pending')->where('created_by', $user->id)->count(),
                'amendments_for_me' => AmendmentRequest::where('status', 'pending')->where('requested_by', '!=', $user->id)
                    ->whereHas('transaction', fn ($t) => $t->where($own, $user->id))->count(),
            ],
            'partners' => $partnerRows,
            'open_jobs' => $openJobs->count(),
            'jobs_at_risk' => $risky,
            'recent' => TransactionResource::collection($recent)->resolve($request),
        ]];
    }
}
