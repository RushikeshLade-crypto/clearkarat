<?php

namespace App\Http\Controllers\Api;

use App\Domain\DomainRuleException;
use App\Http\Controllers\Controller;
use App\Models\GoldTransaction;
use App\Models\JobOrder;
use App\Models\User;
use App\Services\LedgerService;
use Illuminate\Http\Request;

/** Karigars of a jeweller, or jewellers of a karigar, with live fine-gold balances. */
class PartnerController extends Controller
{
    public function __construct(private LedgerService $ledger)
    {
    }

    public function index(Request $request)
    {
        $user = $request->user();
        $balances = $this->ledger->balances($user);
        $partners = ($user->isJeweller() ? $user->karigars() : $user->jewellers())->orderBy('name')->get();
        $partnerCol = $user->isJeweller() ? 'karigar_id' : 'jeweller_id';
        $ownCol = $user->isJeweller() ? 'jeweller_id' : 'karigar_id';

        return ['data' => $partners->map(function (User $p) use ($user, $balances, $partnerCol, $ownCol) {
            $openJobs = JobOrder::where($ownCol, $user->id)->where($partnerCol, $p->id)->where('status', 'open')->count();
            $pending = GoldTransaction::where($ownCol, $user->id)->where($partnerCol, $p->id)->where('status', 'pending')->count();
            $last = GoldTransaction::where($ownCol, $user->id)->where($partnerCol, $p->id)->max('updated_at');

            return $p->summary() + [
                'balance_g' => ($balances[$p->id] ?? 0) / 1000,
                'default_wastage_percent' => (float) $p->pivot->default_wastage_percent,
                'open_jobs' => $openJobs,
                'pending_entries' => $pending,
                'last_activity_at' => $last ? \Illuminate\Support\Carbon::parse($last)->toIso8601String() : null,
            ];
        })->values()];
    }

    /** Jeweller adds a karigar by phone. Creates the karigar's account if it does not exist. */
    public function store(Request $request)
    {
        $user = $request->user();
        if (!$user->isJeweller()) {
            abort(403, 'Only jewellers can add karigars.');
        }
        $data = $request->validate([
            'name' => 'required|string|max:80',
            'name_local' => 'nullable|string|max:80',
            'phone' => 'required|string|max:20',
            'city' => 'nullable|string|max:60',
            'password' => 'nullable|string|min:6',
            'default_wastage_percent' => 'nullable|numeric|min:0|max:20',
            'language' => 'nullable|in:en,hi,mr',
        ]);
        $phone = preg_replace('/\D/', '', $data['phone']);
        $karigar = User::where('phone', $phone)->first();
        if ($karigar && !$karigar->isKarigar()) {
            throw new DomainRuleException('This phone number belongs to a jeweller account.');
        }
        $created = false;
        if (!$karigar) {
            $karigar = User::create([
                'name' => $data['name'],
                'name_local' => $data['name_local'] ?? null,
                'phone' => $phone,
                'city' => $data['city'] ?? null,
                'role' => User::KARIGAR,
                'language' => $data['language'] ?? 'mr',
                // Hackathon default. Production: OTP login, no shared default password.
                'password' => $data['password'] ?? 'karigar123',
            ]);
            $created = true;
        }
        $user->karigars()->syncWithoutDetaching([
            $karigar->id => ['default_wastage_percent' => $data['default_wastage_percent'] ?? 0, 'status' => 'active'],
        ]);

        return response()->json(['karigar' => $karigar->summary(), 'account_created' => $created], 201);
    }
}
