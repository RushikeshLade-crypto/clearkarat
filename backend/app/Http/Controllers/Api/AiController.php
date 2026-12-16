<?php

namespace App\Http\Controllers\Api;

use App\Domain\DraftParser;
use App\Http\Controllers\Controller;
use App\Models\JobOrder;
use Illuminate\Http\Request;

/**
 * Converts a voice transcript or typed sentence into a draft transaction.
 *
 * Speech-to-text happens on the device (Android/iOS speech engines support hi-IN and mr-IN)
 * or via Bhashini ASR; this endpoint receives the text. The rule-based DraftParser is the default
 * because it is instant, free and works offline. To use an LLM instead, implement the same
 * output shape and swap it in here.
 */
class AiController extends Controller
{
    public function parse(Request $request)
    {
        $data = $request->validate(['text' => 'required|string|max:500']);
        $user = $request->user();

        $partners = ($user->isJeweller() ? $user->karigars() : $user->jewellers())->get()
            ->map(fn ($p) => ['id' => $p->id, 'name' => $p->name, 'name_local' => $p->name_local])->all();
        $draft = DraftParser::parse($data['text'], $partners);

        // For a karigar user the matched name is a jeweller; expose it generically too.
        $draft['counterparty_id'] = $draft['karigar_id'];
        $draft['suggested_job'] = null;
        if ($draft['karigar_id']) {
            $jobs = JobOrder::where($user->isJeweller() ? 'jeweller_id' : 'karigar_id', $user->id)
                ->where($user->isJeweller() ? 'karigar_id' : 'jeweller_id', $draft['karigar_id'])
                ->where('status', 'open')->orderBy('due_date')->get();
            if ($jobs->count() >= 1) {
                $j = $jobs->first();
                $draft['suggested_job'] = ['id' => $j->id, 'code' => $j->code, 'item_description' => $j->item_description, 'open_jobs' => $jobs->count()];
            }
        }

        return ['data' => $draft];
    }
}
