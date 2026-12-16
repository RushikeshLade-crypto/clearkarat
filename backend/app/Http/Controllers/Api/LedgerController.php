<?php

namespace App\Http\Controllers\Api;

use App\Domain\DomainRuleException;
use App\Domain\ReconciliationCalculator;
use App\Http\Controllers\Controller;
use App\Models\GoldTransaction;
use App\Models\User;
use App\Services\LedgerService;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;

class LedgerController extends Controller
{
    public function __construct(private LedgerService $ledger)
    {
    }

    /** Recompute the hash chain for one jeweller-karigar pair. */
    public function verify(Request $request)
    {
        $user = $request->user();
        $partnerId = $request->integer('partner_id');
        if (!$user->isLinkedWith($partnerId)) {
            throw new DomainRuleException('Choose one of your partners.');
        }
        [$j, $k] = $user->isJeweller() ? [$user->id, $partnerId] : [$partnerId, $user->id];

        return ['data' => $this->ledger->verifyChain($j, $k)];
    }

    /** Monthly reconciliation and settlement proposal for each partner (or one). */
    public function reconciliation(Request $request)
    {
        $user = $request->user();
        $month = (string) $request->input('month', now()->format('Y-m'));
        if (!preg_match('/^\d{4}-\d{2}$/', $month)) {
            throw new DomainRuleException('Month must look like 2026-12.');
        }
        $start = Carbon::createFromFormat('Y-m-d H:i:s', "{$month}-01 00:00:00");
        $end = $start->copy()->addMonth();

        $partnerIds = $user->partnerIds();
        if ($request->filled('partner_id')) {
            $pid = $request->integer('partner_id');
            if (!in_array($pid, $partnerIds, true)) {
                throw new DomainRuleException('Choose one of your partners.');
            }
            $partnerIds = [$pid];
        }

        $rows = [];
        foreach (User::whereIn('id', $partnerIds)->orderBy('name')->get() as $partner) {
            [$j, $k] = $user->isJeweller() ? [$user->id, $partner->id] : [$partner->id, $user->id];
            $opening = $this->ledger->pairBalanceMg($j, $k, $start->format('Y-m-d H:i:s'));
            $entries = GoldTransaction::where('jeweller_id', $j)->where('karigar_id', $k)
                ->where('status', 'approved')
                ->where('approved_at', '>=', $start->format('Y-m-d H:i:s'))
                ->where('approved_at', '<', $end->format('Y-m-d H:i:s'))
                ->orderBy('sequence')->get();

            // A correction made within the same month: hide the superseded original and its
            // reversal from the breakdown (they cancel out exactly), so totals read naturally.
            $ids = $entries->pluck('id')->all();
            $hidden = [];
            foreach ($entries as $t) {
                if ($t->reverses_id && in_array($t->reverses_id, $ids, true)) {
                    $hidden[] = $t->id;
                    $hidden[] = $t->reverses_id;
                }
            }
            $visible = $entries->reject(fn ($t) => in_array($t->id, $hidden, true));

            $calc = ReconciliationCalculator::compute($opening, $visible->map(fn ($t) => [
                'type' => $t->type->value,
                'fine_mg' => $t->fine_mg,
                'wastage_mg' => $t->wastage_mg,
                'allowed_wastage_mg' => $t->allowed_wastage_mg,
                'balance_effect_mg' => $t->balance_effect_mg,
            ])->values()->all());

            $toG = fn (int $mg) => $mg / 1000;
            $rows[] = [
                'partner' => $partner->summary(),
                'month' => $month,
                'opening_g' => $toG($calc['opening_mg']),
                'issued_g' => $toG($calc['issued_mg']),
                'returned_g' => $toG($calc['returned_mg']),
                'wastage_g' => $toG($calc['wastage_mg']),
                'allowed_wastage_g' => $toG($calc['allowed_wastage_mg']),
                'excess_wastage_g' => $toG($calc['excess_wastage_mg']),
                'adjustments_g' => $toG($calc['adjustments_mg']),
                'closing_g' => $toG($calc['closing_mg']),
                'proposal' => [
                    'action' => $calc['proposal']['action'],
                    'amount_g' => $toG($calc['proposal']['amount_mg']),
                    'notes' => $calc['proposal']['notes'],
                ],
                'chain' => $this->ledger->verifyChain($j, $k),
                'entries' => $entries->map(fn ($t) => [
                    'id' => $t->id,
                    'code' => $t->code,
                    'type' => $t->type->value,
                    'approved_at' => $t->approved_at?->toIso8601String(),
                    'gross_g' => $toG($t->gross_mg),
                    'fineness' => $t->fineness,
                    'fine_g' => $toG($t->fine_mg),
                    'wastage_g' => $toG($t->wastage_mg),
                    'balance_effect_g' => $toG($t->balance_effect_mg),
                    'corrected' => in_array($t->id, $hidden, true),
                ])->values(),
            ];
        }

        return ['data' => $rows, 'month' => $month];
    }
}
