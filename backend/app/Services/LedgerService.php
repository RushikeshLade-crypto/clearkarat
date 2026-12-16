<?php

namespace App\Services;

use App\Domain\DomainRuleException;
use App\Domain\LedgerHasher;
use App\Domain\Purity;
use App\Domain\TransactionStatus;
use App\Domain\TransactionType;
use App\Domain\Weight;
use App\Models\AmendmentRequest;
use App\Models\GoldTransaction;
use App\Models\JobOrder;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/**
 * The single place where gold ledger entries are created, approved, rejected and amended.
 * Rules enforced here:
 *  - only the two linked parties can see or act on an entry;
 *  - the creator can never approve their own entry;
 *  - approved entries are sealed into a per-pair hash chain and never change;
 *  - corrections go through an amendment the other party must approve, producing a
 *    reversal entry plus a corrected entry (the original stays in the history).
 */
class LedgerService
{
    public function __construct(private NotificationService $notifier)
    {
    }

    // ---------------------------------------------------------------- create / edit

    public function create(User $actor, array $in): GoldTransaction
    {
        $type = TransactionType::tryFrom((string) ($in['type'] ?? ''));
        if (!$type || !$type->isUserCreatable()) {
            throw new DomainRuleException('Type must be "issue" or "return".');
        }

        if (!empty($in['client_uuid'])) {
            $existing = GoldTransaction::where('created_by', $actor->id)->where('client_uuid', $in['client_uuid'])->first();
            if ($existing) {
                return $existing; // offline sync retry: idempotent
            }
        }

        [$jewellerId, $karigarId] = $this->resolvePair($actor, $in);
        $job = $this->resolveJob($in['job_order_id'] ?? null, $jewellerId, $karigarId);
        $values = $this->computeValues($type, $in, $job, $jewellerId, $karigarId);
        $submit = filter_var($in['submit'] ?? true, FILTER_VALIDATE_BOOLEAN);

        $tx = DB::transaction(function () use ($actor, $in, $type, $jewellerId, $karigarId, $job, $values, $submit) {
            $tx = GoldTransaction::create($values + [
                'code' => 'TMP-' . Str::random(12),
                'client_uuid' => $in['client_uuid'] ?? null,
                'jeweller_id' => $jewellerId,
                'karigar_id' => $karigarId,
                'job_order_id' => $job?->id,
                'type' => $type,
                'status' => $submit ? TransactionStatus::Pending : TransactionStatus::Draft,
                'notes' => $this->cleanNotes($in['notes'] ?? null),
                'source' => in_array($in['source'] ?? '', ['manual', 'voice', 'image', 'scan', 'sync'], true) ? $in['source'] : 'manual',
                'created_by' => $actor->id,
                'qr_token' => Str::random(40),
            ]);
            $tx->code = $this->codeFor($tx);
            $tx->save();

            return $tx;
        });

        if ($submit) {
            $this->notifyPending($tx, $actor);
        }

        return $tx->fresh();
    }

    public function update(User $actor, GoldTransaction $tx, array $in): GoldTransaction
    {
        $this->assertCreator($actor, $tx);
        if ($tx->status !== TransactionStatus::Draft) {
            throw new DomainRuleException('Only drafts can be edited. Withdraw a pending entry first.');
        }
        $merged = [
            'gross_weight_g' => $in['gross_weight_g'] ?? $tx->gross_mg / 1000,
            'purity' => $in['purity'] ?? $tx->fineness,
            'wastage_g' => array_key_exists('wastage_g', $in) ? $in['wastage_g'] : ($tx->type === TransactionType::Return ? $tx->wastage_mg / 1000 : null),
        ];
        $jobId = array_key_exists('job_order_id', $in) ? $in['job_order_id'] : $tx->job_order_id;
        $job = $this->resolveJob($jobId, $tx->jeweller_id, $tx->karigar_id);

        $tx->fill($this->computeValues($tx->type, $merged, $job, $tx->jeweller_id, $tx->karigar_id));
        $tx->job_order_id = $job?->id;
        if (array_key_exists('notes', $in)) {
            $tx->notes = $this->cleanNotes($in['notes']);
        }
        $tx->save();

        return $tx->fresh();
    }

    public function submit(User $actor, GoldTransaction $tx): GoldTransaction
    {
        $this->assertCreator($actor, $tx);
        $tx->status->assertCanMoveTo(TransactionStatus::Pending);
        if ($tx->status !== TransactionStatus::Draft) {
            throw new DomainRuleException('Only drafts can be submitted.');
        }
        $tx->status = TransactionStatus::Pending;
        $tx->save();
        $this->notifyPending($tx, $actor);

        return $tx->fresh();
    }

    public function withdraw(User $actor, GoldTransaction $tx): GoldTransaction
    {
        $this->assertCreator($actor, $tx);
        if ($tx->status !== TransactionStatus::Pending) {
            throw new DomainRuleException('Only pending entries can be withdrawn.');
        }
        $tx->status = TransactionStatus::Draft;
        $tx->save();

        return $tx->fresh();
    }

    public function deleteDraft(User $actor, GoldTransaction $tx): void
    {
        $this->assertCreator($actor, $tx);
        if ($tx->status !== TransactionStatus::Draft) {
            throw new DomainRuleException('Only drafts can be deleted.');
        }
        $tx->delete();
    }

    // ---------------------------------------------------------------- approve / reject

    public function approve(User $actor, GoldTransaction $tx): GoldTransaction
    {
        $this->assertApprover($actor, $tx);
        $this->seal($tx, $actor->id);
        $this->notifier->notify($tx->created_by, 'tx_approved', ['code' => $tx->code, 'who' => $actor->name], ['transaction_id' => $tx->id]);

        return $tx->fresh();
    }

    public function reject(User $actor, GoldTransaction $tx, string $reason): GoldTransaction
    {
        $this->assertApprover($actor, $tx);
        $reason = trim($reason);
        if ($reason === '') {
            throw new DomainRuleException('Please give a reason for rejecting.');
        }
        $tx->status = TransactionStatus::Rejected;
        $tx->rejected_reason = Str::limit($reason, 250);
        $tx->save();
        $this->notifier->notify($tx->created_by, 'tx_rejected', ['code' => $tx->code, 'who' => $actor->name, 'reason' => $reason], ['transaction_id' => $tx->id]);

        return $tx->fresh();
    }

    // ---------------------------------------------------------------- amendments

    public function requestAmendment(User $actor, GoldTransaction $tx, array $in): AmendmentRequest
    {
        $this->assertParty($actor, $tx);
        if ($tx->status !== TransactionStatus::Approved) {
            throw new DomainRuleException('Only approved entries need an amendment. Drafts can simply be edited.');
        }
        if ($tx->type === TransactionType::Reversal) {
            throw new DomainRuleException('System reversal entries cannot be amended.');
        }
        if ($tx->superseded_by_id) {
            throw new DomainRuleException('This entry was already corrected. Amend the latest version instead.');
        }
        if ($tx->amendments()->where('status', 'pending')->exists()) {
            throw new DomainRuleException('A correction for this entry is already waiting for approval.');
        }
        $reason = trim((string) ($in['reason'] ?? ''));
        if ($reason === '') {
            throw new DomainRuleException('Please explain why this entry needs correcting.');
        }

        $proposed = [];
        foreach (['gross_weight_g', 'purity', 'wastage_g', 'notes'] as $field) {
            if (array_key_exists($field, $in) && $in[$field] !== null && $in[$field] !== '') {
                $proposed[$field] = $field === 'notes' ? $this->cleanNotes($in[$field]) : $in[$field];
            }
        }
        if (!$proposed) {
            throw new DomainRuleException('Propose at least one corrected value.');
        }
        if (isset($proposed['purity'])) {
            $proposed['purity'] = Purity::toFineness($proposed['purity']);
        }
        // Validate and make sure something actually changes.
        $after = $this->computeValues($tx->type, $this->mergedInput($tx, $proposed), $tx->jobOrder, $tx->jeweller_id, $tx->karigar_id);
        $noteChanged = array_key_exists('notes', $proposed) && $proposed['notes'] !== $tx->notes;
        if (!$noteChanged && $after['gross_mg'] === $tx->gross_mg && $after['fineness'] === $tx->fineness && $after['wastage_mg'] === $tx->wastage_mg) {
            throw new DomainRuleException('The proposed values are the same as the approved entry.');
        }

        $am = AmendmentRequest::create([
            'gold_transaction_id' => $tx->id,
            'requested_by' => $actor->id,
            'reason' => Str::limit($reason, 250),
            'proposed' => $proposed,
            'status' => 'pending',
        ]);
        $this->notifier->notify($tx->counterpartyOf($actor), 'amendment_requested', ['code' => $tx->code, 'who' => $actor->name, 'reason' => $reason], ['amendment_id' => $am->id, 'transaction_id' => $tx->id]);

        return $am;
    }

    public function approveAmendment(User $actor, AmendmentRequest $am): AmendmentRequest
    {
        $orig = $this->assertAmendmentResponder($actor, $am);

        DB::transaction(function () use ($actor, $am, $orig) {
            $reversal = GoldTransaction::create([
                'code' => 'TMP-' . Str::random(12),
                'jeweller_id' => $orig->jeweller_id,
                'karigar_id' => $orig->karigar_id,
                'job_order_id' => $orig->job_order_id,
                'type' => TransactionType::Reversal,
                'status' => TransactionStatus::Pending,
                'gross_mg' => $orig->gross_mg,
                'fineness' => $orig->fineness,
                'fine_mg' => $orig->fine_mg,
                'wastage_mg' => $orig->wastage_mg,
                'allowed_wastage_mg' => $orig->allowed_wastage_mg,
                'balance_effect_mg' => -$orig->balance_effect_mg,
                'reverses_id' => $orig->id,
                'notes' => "Reversal of {$orig->code} (correction #{$am->id}: {$am->reason})",
                'source' => 'amendment',
                'created_by' => $am->requested_by,
                'qr_token' => Str::random(40),
            ]);
            $reversal->code = $this->codeFor($reversal);
            $reversal->save();
            $this->seal($reversal, $actor->id);

            $values = $this->computeValues($orig->type, $this->mergedInput($orig, $am->proposed), $orig->jobOrder, $orig->jeweller_id, $orig->karigar_id);
            $correction = GoldTransaction::create($values + [
                'code' => 'TMP-' . Str::random(12),
                'jeweller_id' => $orig->jeweller_id,
                'karigar_id' => $orig->karigar_id,
                'job_order_id' => $orig->job_order_id,
                'type' => $orig->type,
                'status' => TransactionStatus::Pending,
                'amends_id' => $orig->id,
                'notes' => $am->proposed['notes'] ?? $orig->notes,
                'source' => 'amendment',
                'created_by' => $am->requested_by,
                'qr_token' => Str::random(40),
            ]);
            $correction->code = $this->codeFor($correction);
            $correction->save();
            $this->seal($correction, $actor->id);

            $orig->superseded_by_id = $correction->id; // the only column allowed to change on a sealed row
            $orig->save();

            $am->update([
                'status' => 'approved',
                'resolved_by' => $actor->id,
                'resolved_at' => now(),
                'reversal_id' => $reversal->id,
                'correction_id' => $correction->id,
            ]);
        });

        $this->notifier->notify($am->requested_by, 'amendment_approved', ['code' => $orig->code, 'who' => $actor->name], ['amendment_id' => $am->id]);

        return $am->fresh();
    }

    public function rejectAmendment(User $actor, AmendmentRequest $am, string $reason): AmendmentRequest
    {
        $orig = $this->assertAmendmentResponder($actor, $am);
        $reason = trim($reason);
        if ($reason === '') {
            throw new DomainRuleException('Please give a reason for declining.');
        }
        $am->update([
            'status' => 'rejected',
            'resolved_by' => $actor->id,
            'resolved_at' => now(),
            'rejection_reason' => Str::limit($reason, 250),
        ]);
        $this->notifier->notify($am->requested_by, 'amendment_rejected', ['code' => $orig->code, 'who' => $actor->name, 'reason' => $reason], ['amendment_id' => $am->id]);

        return $am->fresh();
    }

    // ---------------------------------------------------------------- ledger queries

    public function verifyChain(int $jewellerId, int $karigarId): array
    {
        $entries = GoldTransaction::where('jeweller_id', $jewellerId)->where('karigar_id', $karigarId)
            ->where('status', TransactionStatus::Approved->value)->orderBy('sequence')->get();

        $result = LedgerHasher::verify($entries->map(fn (GoldTransaction $t) => [
            'payload' => $t->hashPayload(),
            'prev_hash' => $t->prev_hash,
            'entry_hash' => $t->entry_hash,
            'sequence' => $t->sequence,
        ])->all());

        return $result + [
            'jeweller_id' => $jewellerId,
            'karigar_id' => $karigarId,
            'entries' => $entries->count(),
            'head_hash' => $entries->last()?->entry_hash,
            'broken_code' => $result['broken_at'] ? $entries->firstWhere('sequence', $result['broken_at'])?->code : null,
        ];
    }

    /** Fine gold (mg) currently held by each karigar for a jeweller, or by a karigar for each jeweller. */
    public function balances(User $user): array
    {
        $col = $user->isJeweller() ? 'karigar_id' : 'jeweller_id';
        $own = $user->isJeweller() ? 'jeweller_id' : 'karigar_id';

        return GoldTransaction::where($own, $user->id)->where('status', TransactionStatus::Approved->value)
            ->selectRaw("{$col} as partner_id, SUM(balance_effect_mg) as balance")
            ->groupBy($col)->pluck('balance', 'partner_id')
            ->mapWithKeys(fn ($v, $k) => [(int) $k => (int) $v])->all();
    }

    public function pairBalanceMg(int $jewellerId, int $karigarId, ?string $before = null): int
    {
        $q = GoldTransaction::where('jeweller_id', $jewellerId)->where('karigar_id', $karigarId)
            ->where('status', TransactionStatus::Approved->value);
        if ($before) {
            $q->where('approved_at', '<', $before);
        }

        return (int) $q->sum('balance_effect_mg');
    }

    // ---------------------------------------------------------------- internals

    /** Seal a pending entry into the pair's hash chain. */
    private function seal(GoldTransaction $tx, int $approverId): void
    {
        DB::transaction(function () use ($tx, $approverId) {
            $current = GoldTransaction::whereKey($tx->id)->lockForUpdate()->firstOrFail();
            if ($current->status !== TransactionStatus::Pending) {
                throw new DomainRuleException("Entry {$current->code} is {$current->status->value}, not pending.");
            }
            $last = GoldTransaction::where('jeweller_id', $tx->jeweller_id)->where('karigar_id', $tx->karigar_id)
                ->where('status', TransactionStatus::Approved->value)
                ->orderByDesc('sequence')->lockForUpdate()->first();

            $tx->status = TransactionStatus::Approved;
            $tx->approved_by = $approverId;
            $tx->approved_at = now()->startOfSecond();
            $tx->sequence = ($last?->sequence ?? 0) + 1;
            $tx->prev_hash = $last?->entry_hash ?? LedgerHasher::GENESIS;
            $tx->entry_hash = LedgerHasher::hash($tx->hashPayload(), $tx->prev_hash);
            $tx->save();
        });
    }

    private function computeValues(TransactionType $type, array $in, ?JobOrder $job, int $jewellerId, int $karigarId): array
    {
        $gross = Weight::gramsToMg($in['gross_weight_g'] ?? null);
        if ($gross <= 0) {
            throw new DomainRuleException('Gross weight must be more than 0 g.');
        }
        if ($gross > 100_000_000) {
            throw new DomainRuleException('Gross weight looks too large. Please check.');
        }
        $fineness = Purity::toFineness($in['purity'] ?? $in['purity_fineness'] ?? null);
        $fine = Weight::fineMg($gross, $fineness);

        $wastage = 0;
        $allowed = 0;
        if ($type === TransactionType::Return) {
            $percent = $job ? (float) $job->agreed_wastage_percent : $this->defaultWastagePercent($jewellerId, $karigarId);
            $allowed = Weight::percentOf($fine, $percent);
            $w = $in['wastage_g'] ?? null;
            $wastage = ($w === null || $w === '') ? $allowed : Weight::gramsToMg($w);
        }

        return [
            'gross_mg' => $gross,
            'fineness' => $fineness,
            'fine_mg' => $fine,
            'wastage_mg' => $wastage,
            'allowed_wastage_mg' => $allowed,
            'balance_effect_mg' => $type->balanceEffect($fine, $wastage),
        ];
    }

    private function mergedInput(GoldTransaction $tx, array $proposed): array
    {
        return [
            'gross_weight_g' => $proposed['gross_weight_g'] ?? $tx->gross_mg / 1000,
            'purity' => $proposed['purity'] ?? $tx->fineness,
            'wastage_g' => $proposed['wastage_g'] ?? ($tx->type === TransactionType::Return ? $tx->wastage_mg / 1000 : null),
        ];
    }

    private function defaultWastagePercent(int $jewellerId, int $karigarId): float
    {
        return (float) DB::table('karigar_links')->where('jeweller_id', $jewellerId)
            ->where('karigar_id', $karigarId)->value('default_wastage_percent');
    }

    private function resolvePair(User $actor, array $in): array
    {
        if ($actor->isJeweller()) {
            $karigarId = (int) ($in['karigar_id'] ?? $in['counterparty_id'] ?? 0);
            if (!$karigarId || !$actor->isLinkedWith($karigarId)) {
                throw new DomainRuleException('Choose one of your karigars.');
            }

            return [$actor->id, $karigarId];
        }

        $jewellerId = (int) ($in['jeweller_id'] ?? $in['counterparty_id'] ?? 0);
        $partners = $actor->partnerIds();
        if (!$jewellerId && count($partners) === 1) {
            $jewellerId = $partners[0];
        }
        if (!$jewellerId || !in_array($jewellerId, $partners, true)) {
            throw new DomainRuleException('Choose the jeweller you are working with.');
        }

        return [$jewellerId, $actor->id];
    }

    private function resolveJob(int|string|null $jobId, int $jewellerId, int $karigarId): ?JobOrder
    {
        if (!$jobId) {
            return null;
        }
        $job = JobOrder::find($jobId);
        if (!$job || $job->jeweller_id !== $jewellerId || $job->karigar_id !== $karigarId) {
            throw new DomainRuleException('This job does not belong to this jeweller and karigar.');
        }
        if ($job->status !== 'open') {
            throw new DomainRuleException("Job {$job->code} is {$job->status}.");
        }

        return $job;
    }

    private function codeFor(GoldTransaction $tx): string
    {
        return sprintf('CK-%s-%05d', ($tx->created_at ?? now())->format('Y'), $tx->id);
    }

    private function cleanNotes(mixed $notes): ?string
    {
        $notes = trim((string) $notes);

        return $notes === '' ? null : Str::limit($notes, 500);
    }

    private function notifyPending(GoldTransaction $tx, User $actor): void
    {
        $this->notifier->notify($tx->approverId(), 'tx_pending', [
            'who' => $actor->name,
            'type' => $tx->type->value,
            'weight' => Weight::format($tx->gross_mg),
            'code' => $tx->code,
        ], ['transaction_id' => $tx->id, 'qr' => $tx->qrPayload()]);
    }

    private function assertParty(User $actor, GoldTransaction $tx): void
    {
        if (!$tx->isParty($actor)) {
            abort(403, 'You are not a party to this transaction.');
        }
    }

    private function assertCreator(User $actor, GoldTransaction $tx): void
    {
        $this->assertParty($actor, $tx);
        if ($tx->created_by !== $actor->id) {
            throw new DomainRuleException('Only the person who recorded this entry can do that.');
        }
    }

    private function assertApprover(User $actor, GoldTransaction $tx): void
    {
        $this->assertParty($actor, $tx);
        if ($tx->status !== TransactionStatus::Pending) {
            throw new DomainRuleException("This entry is {$tx->status->value}, not waiting for approval.");
        }
        if ($actor->id !== $tx->approverId()) {
            throw new DomainRuleException('You recorded this entry, so the other party must approve it.');
        }
    }

    private function assertAmendmentResponder(User $actor, AmendmentRequest $am): GoldTransaction
    {
        $orig = $am->transaction;
        $this->assertParty($actor, $orig);
        if ($am->status !== 'pending') {
            throw new DomainRuleException("This correction is already {$am->status}.");
        }
        if ($am->requested_by === $actor->id) {
            throw new DomainRuleException('You asked for this correction, so the other party must respond.');
        }
        if ($orig->superseded_by_id) {
            throw new DomainRuleException('This entry was already corrected.');
        }

        return $orig;
    }
}
