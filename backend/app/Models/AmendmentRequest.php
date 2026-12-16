<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/** A proposed correction to an approved transaction. Takes effect only when the other party agrees. */
class AmendmentRequest extends Model
{
    protected $guarded = ['id'];

    protected function casts(): array
    {
        return [
            'proposed' => 'array',
            'resolved_at' => 'datetime',
            'gold_transaction_id' => 'integer',
            'requested_by' => 'integer',
            'resolved_by' => 'integer',
        ];
    }

    public function transaction(): BelongsTo
    {
        return $this->belongsTo(GoldTransaction::class, 'gold_transaction_id');
    }

    public function requester(): BelongsTo
    {
        return $this->belongsTo(User::class, 'requested_by');
    }

    public function toApi(?User $viewer = null): array
    {
        $tx = $this->transaction;

        return [
            'id' => $this->id,
            'transaction_id' => $this->gold_transaction_id,
            'transaction_code' => $tx?->code,
            'requested_by' => $this->requester?->summary(),
            'reason' => $this->reason,
            'proposed' => $this->proposed,
            'current' => $tx ? [
                'gross_weight_g' => $tx->gross_mg / 1000,
                'purity_fineness' => $tx->fineness,
                'wastage_g' => $tx->wastage_mg / 1000,
                'notes' => $tx->notes,
            ] : null,
            'status' => $this->status,
            'rejection_reason' => $this->rejection_reason,
            'resolved_at' => $this->resolved_at?->toIso8601String(),
            'correction_id' => $this->correction_id,
            'reversal_id' => $this->reversal_id,
            'can_respond' => $viewer !== null && $this->status === 'pending' && $tx !== null
                && $tx->isParty($viewer) && $viewer->id !== $this->requested_by,
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
