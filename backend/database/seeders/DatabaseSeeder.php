<?php

namespace Database\Seeders;

use App\Models\GoldTransaction;
use App\Models\JobOrder;
use App\Models\User;
use App\Services\LedgerService;
use Illuminate\Database\Seeder;
use Illuminate\Support\Carbon;

/**
 * Demo data for the hackathon. Every entry goes through LedgerService, so the
 * hash chains are real and verifiable. Logins (password: "password"):
 *   Jeweller  9000000001  Prakash Kulkarni, Shree Ganesh Jewellers, Pune
 *   Karigar   9000000002  Ramesh Sonar
 *   Karigar   9000000003  Suresh Pawar
 *   Karigar   9000000004  Anil Karmakar
 */
class DatabaseSeeder extends Seeder
{
    public function run(LedgerService $ledger): void
    {
        if (User::where('phone', '9000000001')->exists()) {
            $this->command?->info('Demo data already loaded, skipping.');

            return;
        }
        $today = Carbon::today();
        $at = function (string $date, string $time = '11:00') {
            Carbon::setTestNow(Carbon::parse("{$date} {$time}"));
        };

        $at($today->copy()->subMonths(4)->toDateString());
        $jeweller = User::create([
            'name' => 'Prakash Kulkarni', 'name_local' => 'प्रकाश कुलकर्णी', 'phone' => '9000000001',
            'role' => User::JEWELLER, 'business_name' => 'Shree Ganesh Jewellers', 'city' => 'Pune',
            'language' => 'en', 'password' => 'password',
        ]);
        $ramesh = $this->karigar('Ramesh Sonar', 'रमेश सोनार', '9000000002', 'mr', true);
        $suresh = $this->karigar('Suresh Pawar', 'सुरेश पवार', '9000000003', 'mr', false);
        $anil = $this->karigar('Anil Karmakar', 'अनिल कर्मकार', '9000000004', 'hi', true);
        $jeweller->karigars()->attach([
            $ramesh->id => ['default_wastage_percent' => 2.5, 'status' => 'active'],
            $suresh->id => ['default_wastage_percent' => 3.0, 'status' => 'active'],
            $anil->id => ['default_wastage_percent' => 2.0, 'status' => 'active'],
        ]);

        $d = fn (int $daysAgo) => $today->copy()->subDays($daysAgo)->toDateString();
        $job = function (User $k, string $customer, string $item, string $occasion, ?string $due, float $wastage, ?float $expected = null) use ($jeweller) {
            $j = JobOrder::create([
                'code' => 'TMP-' . uniqid(), 'jeweller_id' => $jeweller->id, 'karigar_id' => $k->id,
                'customer_name' => $customer, 'item_description' => $item, 'occasion' => $occasion,
                'due_date' => $due, 'agreed_wastage_percent' => $wastage,
                'expected_weight_mg' => $expected ? (int) round($expected * 1000) : null, 'status' => 'open',
            ]);
            $j->update(['code' => sprintf('JOB-%05d', $j->id)]);

            return $j;
        };
        // issue by jeweller, approved by karigar
        $issue = function (User $k, ?JobOrder $j, float $g, int $purity, string $notes, string $date, ?string $approveDate = null) use ($ledger, $jeweller, $at) {
            $at($date, '11:15');
            $tx = $ledger->create($jeweller, ['type' => 'issue', 'karigar_id' => $k->id, 'job_order_id' => $j?->id, 'gross_weight_g' => $g, 'purity' => $purity, 'notes' => $notes]);
            $at($approveDate ?? $date, '11:40');

            return $ledger->approve($k, $tx);
        };
        // return by karigar, approved by jeweller
        $return = function (User $k, ?JobOrder $j, float $g, int $purity, ?float $wastage, string $notes, string $date, bool $approve = true) use ($ledger, $jeweller, $at) {
            $at($date, '17:20');
            $tx = $ledger->create($k, ['type' => 'return', 'jeweller_id' => $jeweller->id, 'job_order_id' => $j?->id, 'gross_weight_g' => $g, 'purity' => $purity, 'wastage_g' => $wastage, 'notes' => $notes, 'source' => 'scan']);
            if (!$approve) {
                return $tx;
            }
            $at($date, '17:45');

            return $ledger->approve($jeweller, $tx);
        };

        // ---- Older, completed work (gives the trust profile and reconciliation real history)
        $at($d(70));
        $old = $job($anil, 'Kulkarni family', 'Pair of earrings (jhumka)', 'festival', $d(50), 2.0, 14);
        $issue($anil, $old, 16, 22, 'Bar for jhumka pair', $d(68));
        $return($anil, $old, 14.2, 22, null, 'Jhumka pair delivered', $d(52));
        $old->update(['status' => 'completed', 'completed_at' => Carbon::parse($d(52))]);

        $at($d(40));
        $mangal = $job($ramesh, 'Kale family', 'Mangalsutra with vati', 'wedding', $d(18), 2.5, 19);
        $issue($ramesh, $mangal, 20, 22, 'Fine bar 20 g', $d(36));
        $return($ramesh, $mangal, 19.2, 22, 0.5, 'Mangalsutra finished', $d(20));
        $mangal->update(['status' => 'completed', 'completed_at' => Carbon::parse($d(20))]);

        // A correction: jeweller typed 25 g, scale showed 24.5 g. Fixed by mutual amendment.
        $at($d(30));
        $chain = $job($suresh, 'Gaikwad family', 'Gold chain 24 inch', 'birthday', $d(10), 3.0, 22);
        $wrong = $issue($suresh, $chain, 25, 22, 'Chain work', $d(28));
        $at($d(27), '10:05');
        $am = $ledger->requestAmendment($suresh, $wrong, ['reason' => 'Scale at my shop shows 24.5 g, not 25 g', 'gross_weight_g' => 24.5]);
        $at($d(27), '12:30');
        $ledger->approveAmendment($jeweller, $am);
        $return($suresh, $chain, 22.1, 22, null, 'Chain ready', $d(12));
        $chain->update(['status' => 'completed', 'completed_at' => Carbon::parse($d(11))]);

        // ---- This month's live orders (wedding season)
        $at($d(16));
        $bridal = $job($ramesh, 'Patil family', 'Bridal necklace set (thushi + mohan mala)', 'wedding', $today->copy()->addDays(8)->toDateString(), 2.5, 45);
        $issue($ramesh, $bridal, 50, 22, 'Bridal set - first lot', $d(11));

        $bangles = $job($suresh, 'Deshmukh family', 'Pair of bangles (patli)', 'wedding', $today->copy()->addDays(3)->toDateString(), 3.0, 28);
        $issue($suresh, $bangles, 30, 22, 'Bangles - full lot', $d(15));
        $return($suresh, $bangles, 14.5, 22, null, 'First bangle done', $d(4));

        $ring = $job($anil, 'Joshi family', 'Engagement ring set', 'engagement', $today->copy()->addDays(35)->toDateString(), 2.0, 10);
        $issue($anil, $ring, 12, 18, 'Rings, 18K for stone setting', $d(6));

        $job($suresh, 'Shinde family', 'Temple jewellery haar', 'wedding', $today->copy()->addDays(13)->toDateString(), 3.0, 60);

        // ---- Pending items for the live demo
        $return($anil, $ring, 5.2, 18, 0.15, 'First ring ready for stone setting', $d(1), false);  // jeweller must approve (wastage above agreed)
        $at($d(0), '10:30');
        $ledger->create($jeweller, ['type' => 'issue', 'karigar_id' => $ramesh->id, 'job_order_id' => $bridal->id, 'gross_weight_g' => 10, 'purity' => 22, 'notes' => 'Bridal set - second lot']); // Ramesh must approve

        Carbon::setTestNow();
        $this->command?->info('Seeded ' . GoldTransaction::count() . ' gold transactions.');
    }

    private function karigar(string $name, string $local, string $phone, string $lang, bool $public): User
    {
        return User::create([
            'name' => $name, 'name_local' => $local, 'phone' => $phone, 'role' => User::KARIGAR,
            'city' => 'Pune', 'language' => $lang, 'profile_public' => $public, 'password' => 'password',
        ]);
    }
}
