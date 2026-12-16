<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Database\QueryException;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/**
 * The hackathon demo flow, end to end through the HTTP API:
 * issue -> karigar approves -> return with wastage -> jeweller approves ->
 * edit blocked -> amendment -> balance corrected -> chain verified -> tampering detected.
 */
class GoldFlowTest extends TestCase
{
    use RefreshDatabase;

    private User $jeweller;
    private User $karigar;
    private User $stranger;

    protected function setUp(): void
    {
        parent::setUp();
        $this->jeweller = User::factory()->jeweller()->create(['name' => 'Prakash']);
        $this->karigar = User::factory()->karigar()->create(['name' => 'Ramesh Sonar', 'name_local' => 'रमेश सोनार']);
        $this->stranger = User::factory()->karigar()->create();
        $this->jeweller->karigars()->attach($this->karigar->id, ['default_wastage_percent' => 2.5]);
    }

    private function as(User $u): static
    {
        Sanctum::actingAs($u);

        return $this;
    }

    public function test_login_returns_token(): void
    {
        $this->postJson('/api/auth/login', ['phone' => $this->jeweller->phone, 'password' => 'password'])
            ->assertOk()->assertJsonStructure(['token', 'user' => ['id', 'role']]);
        $this->postJson('/api/auth/login', ['phone' => $this->jeweller->phone, 'password' => 'nope'])
            ->assertStatus(422);
    }

    public function test_full_mutual_approval_flow(): void
    {
        // Jeweller creates an order with an upfront wastage agreement
        $job = $this->as($this->jeweller)->postJson('/api/jobs', [
            'karigar_id' => $this->karigar->id, 'customer_name' => 'Patil', 'item_description' => 'Necklace',
            'occasion' => 'wedding', 'due_date' => now()->addDays(10)->toDateString(), 'agreed_wastage_percent' => 2.5,
        ])->assertCreated()->json('data');

        // 1. Issue 50 g 22K -> pending
        $tx = $this->postJson('/api/transactions', [
            'type' => 'issue', 'karigar_id' => $this->karigar->id, 'job_order_id' => $job['id'],
            'gross_weight_g' => 50, 'purity' => 22,
        ])->assertCreated()->json('data');
        $this->assertSame('pending', $tx['status']);
        $this->assertEquals(45.8, $tx['fine_weight_g']);
        $this->assertStringStartsWith('CLEARKARAT|CK-', $tx['qr_payload']);
        $this->assertFalse($tx['can']['approve'], 'creator must not be able to approve');

        // Creator cannot approve own entry
        $this->postJson("/api/transactions/{$tx['id']}/approve")->assertStatus(422);
        // Stranger cannot see or approve it
        $this->as($this->stranger)->getJson("/api/transactions/{$tx['id']}")->assertForbidden();

        // 2. Karigar scans QR and approves
        $scanned = $this->as($this->karigar)->getJson('/api/scan/' . urlencode($tx['qr_payload']))->assertOk()->json('data');
        $this->assertTrue($scanned['can']['approve']);
        $approved = $this->postJson("/api/transactions/{$tx['id']}/approve")->assertOk()->json('data');
        $this->assertSame('approved', $approved['status']);
        $this->assertSame(1, $approved['sequence']);
        $this->assertNotEmpty($approved['entry_hash']);

        // 3. Karigar returns 45 g 22K, claims 1.5 g wastage (agreed: 2.5% of 41.22 = 1.031 g)
        $ret = $this->postJson('/api/transactions', [
            'type' => 'return', 'jeweller_id' => $this->jeweller->id, 'job_order_id' => $job['id'],
            'gross_weight_g' => 45, 'purity' => 22, 'wastage_g' => 1.5,
        ])->assertCreated()->json('data');
        $this->assertEquals(41.22, $ret['fine_weight_g']);
        $this->assertEquals(1.031, $ret['allowed_wastage_g']);
        $this->assertTrue($ret['wastage_exceeds_agreement']);

        // 4. Jeweller approves
        $this->as($this->jeweller)->postJson("/api/transactions/{$ret['id']}/approve")->assertOk();

        // Balance: 45.8 - 41.22 - 1.5 = 3.08 g fine with karigar
        $partners = $this->getJson('/api/partners')->assertOk()->json('data');
        $this->assertEquals(3.08, $partners[0]['balance_g']);

        // 5. Approved entries cannot be edited or deleted
        $this->patchJson("/api/transactions/{$tx['id']}", ['gross_weight_g' => 40])->assertStatus(422);
        $this->deleteJson("/api/transactions/{$tx['id']}")->assertStatus(422);

        // 6. Amendment: jeweller says the return was really 45.5 g
        $am = $this->postJson("/api/transactions/{$ret['id']}/amendments", [
            'reason' => 'Re-weighed on calibrated scale', 'gross_weight_g' => 45.5,
        ])->assertCreated()->json('data');
        $this->postJson("/api/amendments/{$am['id']}/approve")->assertStatus(422); // requester cannot approve
        $this->as($this->karigar)->postJson("/api/amendments/{$am['id']}/approve")->assertOk()
            ->assertJsonPath('data.status', 'approved');

        // New balance: 45.8 - 41.678 - 1.5 = 2.622 g
        $partners = $this->as($this->jeweller)->getJson('/api/partners')->json('data');
        $this->assertEquals(2.622, $partners[0]['balance_g']);
        $original = $this->getJson("/api/transactions/{$ret['id']}")->json('data');
        $this->assertNotNull($original['superseded_by_id']);
        $this->assertEquals(45, $original['gross_weight_g'], 'original stays in history unchanged');

        // 7. Chain verifies: issue, return, reversal, correction
        $chain = $this->getJson('/api/ledger/verify?partner_id=' . $this->karigar->id)->assertOk()->json('data');
        $this->assertTrue($chain['valid']);
        $this->assertSame(4, $chain['entries']);

        // 8. Reconciliation proposes settlement and flags excess wastage
        $rec = $this->getJson('/api/reconciliation?month=' . now()->format('Y-m'))->assertOk()->json('data.0');
        $this->assertEquals(2.622, $rec['closing_g']);
        $this->assertSame('karigar_returns', $rec['proposal']['action']);
        $this->assertGreaterThan(0, $rec['excess_wastage_g']);

        // 9. Dashboard and notifications
        $this->getJson('/api/dashboard')->assertOk()->assertJsonPath('data.gold_outstanding_g', 2.622);
        $this->as($this->karigar)->getJson('/api/notifications')->assertOk()->assertJsonPath('unread', fn ($n) => $n >= 1);
    }

    public function test_database_blocks_tampering_and_chain_detects_it(): void
    {
        $tx = $this->as($this->jeweller)->postJson('/api/transactions', [
            'type' => 'issue', 'karigar_id' => $this->karigar->id, 'gross_weight_g' => 20, 'purity' => 22,
        ])->json('data');
        $this->as($this->karigar)->postJson("/api/transactions/{$tx['id']}/approve")->assertOk();

        // Direct SQL update is blocked by the trigger
        try {
            DB::table('gold_transactions')->where('id', $tx['id'])->update(['gross_mg' => 1000]);
            $this->fail('Trigger did not block the update');
        } catch (QueryException $e) {
            $this->assertStringContainsString('immutable', $e->getMessage());
        }

        // Even if someone drops the trigger, the hash chain exposes the change
        DB::unprepared('DROP TRIGGER IF EXISTS ck_protect_approved_update');
        DB::table('gold_transactions')->where('id', $tx['id'])->update(['gross_mg' => 1000, 'fine_mg' => 916]);
        $chain = $this->as($this->jeweller)->getJson('/api/ledger/verify?partner_id=' . $this->karigar->id)->json('data');
        $this->assertFalse($chain['valid']);
        $this->assertSame($tx['code'], $chain['broken_code']);
    }

    public function test_offline_sync_is_idempotent(): void
    {
        $uuid = '7d5c6f4e-2b1a-4c3d-9e8f-0a1b2c3d4e5f';
        $payload = ['transactions' => [[
            'client_uuid' => $uuid, 'type' => 'return', 'jeweller_id' => $this->jeweller->id,
            'gross_weight_g' => 10, 'purity' => 22,
        ]]];
        $this->as($this->karigar)->postJson('/api/sync/push', $payload)->assertOk()->assertJsonPath('data.0.result', 'created');
        $this->postJson('/api/sync/push', $payload)->assertOk()->assertJsonPath('data.0.result', 'duplicate');
        $this->assertSame(1, DB::table('gold_transactions')->where('client_uuid', $uuid)->count());
        $this->getJson('/api/sync/pull')->assertOk()->assertJsonCount(1, 'data');
    }

    public function test_voice_parser_endpoint(): void
    {
        $this->as($this->jeweller)->postJson('/api/ai/parse', ['text' => 'रमेशला ५० ग्राम २२ कॅरेट सोने दिले'])
            ->assertOk()
            ->assertJsonPath('data.type', 'issue')
            ->assertJsonPath('data.karigar_id', $this->karigar->id)
            ->assertJsonPath('data.purity_fineness', 916);
    }

    public function test_drafts_are_private_until_submitted(): void
    {
        $tx = $this->as($this->jeweller)->postJson('/api/transactions', [
            'type' => 'issue', 'karigar_id' => $this->karigar->id, 'gross_weight_g' => 5, 'purity' => 18, 'submit' => false,
        ])->assertCreated()->json('data');
        $this->assertSame('draft', $tx['status']);
        $this->as($this->karigar)->getJson('/api/transactions')->assertJsonCount(0, 'data');
        $this->as($this->jeweller)->postJson("/api/transactions/{$tx['id']}/submit")->assertOk();
        $this->as($this->karigar)->getJson('/api/transactions')->assertJsonCount(1, 'data');
    }
}
