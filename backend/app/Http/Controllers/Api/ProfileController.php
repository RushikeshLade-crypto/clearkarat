<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AmendmentRequest;
use App\Models\GoldTransaction;
use App\Models\JobOrder;
use App\Models\User;
use Illuminate\Http\Request;

/**
 * Karigar trust profile, built only from mutually approved records.
 * Visible to the karigar, to jewellers they work with, or to anyone if the karigar makes it public.
 * It reports facts; it never scores or blacklists anyone.
 */
class ProfileController extends Controller
{
    public function show(Request $request, User $karigar)
    {
        $viewer = $request->user();
        if (!$karigar->isKarigar()) {
            abort(404);
        }
        $allowed = $viewer->id === $karigar->id || $viewer->isLinkedWith($karigar->id) || $karigar->profile_public;
        if (!$allowed) {
            abort(403, 'This karigar keeps their profile private.');
        }

        $approved = GoldTransaction::where('karigar_id', $karigar->id)->where('status', 'approved')->whereNull('superseded_by_id');
        $issued = (int) (clone $approved)->where('type', 'issue')->sum('fine_mg');
        $returns = (clone $approved)->where('type', 'return');
        $returnedFine = (int) (clone $returns)->sum('fine_mg');
        $wastage = (int) (clone $returns)->sum('wastage_mg');
        $returnCount = (clone $returns)->count();
        $withinAgreement = (clone $returns)->whereColumn('wastage_mg', '<=', 'allowed_wastage_mg')->count();

        $completed = JobOrder::where('karigar_id', $karigar->id)->where('status', 'completed')->get();
        $onTime = $completed->filter(fn ($j) => !$j->due_date || ($j->completed_at && $j->completed_at->toDateString() <= $j->due_date->toDateString()))->count();

        $txIds = GoldTransaction::where('karigar_id', $karigar->id)->pluck('id');

        return ['data' => [
            'karigar' => $karigar->summary() + ['member_since' => $karigar->created_at?->toDateString(), 'profile_public' => $karigar->profile_public],
            'jewellers_worked_with' => $karigar->jewellers()->count(),
            'verified_entries' => GoldTransaction::where('karigar_id', $karigar->id)->where('status', 'approved')->count(),
            'gold_handled_g' => $issued / 1000,
            'gold_returned_g' => $returnedFine / 1000,
            'average_wastage_percent' => $returnedFine > 0 ? round($wastage * 100 / $returnedFine, 2) : null,
            'returns_within_agreed_wastage_percent' => $returnCount > 0 ? round($withinAgreement * 100 / $returnCount) : null,
            'jobs_completed' => $completed->count(),
            'on_time_delivery_percent' => $completed->count() > 0 ? round($onTime * 100 / $completed->count()) : null,
            'corrections' => AmendmentRequest::whereIn('gold_transaction_id', $txIds)->where('status', 'approved')->count(),
            'note' => 'Built only from entries approved by both parties.',
        ]];
    }
}
