<?php

namespace App\Http\Resources;

use App\Domain\Purity;
use App\Domain\TransactionStatus as S;
use App\Domain\TransactionType as T;
use App\Models\GoldTransaction;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin GoldTransaction */
class TransactionResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        /** @var GoldTransaction $t */
        $t = $this->resource;
        $viewer = $request->user();
        $pendingAmendment = $t->relationLoaded('amendments')
            ? $t->amendments->firstWhere('status', 'pending')
            : $t->amendments()->where('status', 'pending')->first();

        $isCreator = $viewer && $viewer->id === $t->created_by;
        $isApprover = $viewer && $viewer->id === $t->approverId();

        return [
            'id' => $t->id,
            'code' => $t->code,
            'client_uuid' => $t->client_uuid,
            'type' => $t->type->value,
            'status' => $t->status->value,
            'jeweller' => $t->jeweller?->summary(),
            'karigar' => $t->karigar?->summary(),
            'job' => $t->jobOrder ? [
                'id' => $t->jobOrder->id,
                'code' => $t->jobOrder->code,
                'item_description' => $t->jobOrder->item_description,
                'customer_name' => $t->jobOrder->customer_name,
                'agreed_wastage_percent' => (float) $t->jobOrder->agreed_wastage_percent,
            ] : null,
            'gross_weight_g' => $t->gross_mg / 1000,
            'purity_fineness' => $t->fineness,
            'purity_label' => Purity::label($t->fineness),
            'fine_weight_g' => $t->fine_mg / 1000,
            'wastage_g' => $t->wastage_mg / 1000,
            'allowed_wastage_g' => $t->allowed_wastage_mg / 1000,
            'wastage_exceeds_agreement' => $t->type === T::Return && $t->wastage_mg > $t->allowed_wastage_mg,
            'balance_effect_g' => $t->balance_effect_mg / 1000,
            'notes' => $t->notes,
            'source' => $t->source,
            'created_by' => $t->created_by,
            'created_by_role' => $t->created_by === $t->jeweller_id ? 'jeweller' : 'karigar',
            'approver_id' => $t->approverId(),
            'approved_by' => $t->approved_by,
            'approved_at' => $t->approved_at?->toIso8601String(),
            'rejected_reason' => $t->rejected_reason,
            'sequence' => $t->sequence,
            'prev_hash' => $t->prev_hash,
            'entry_hash' => $t->entry_hash,
            'qr_payload' => $t->qrPayload(),
            'reverses_id' => $t->reverses_id,
            'amends_id' => $t->amends_id,
            'superseded_by_id' => $t->superseded_by_id,
            'pending_amendment' => $pendingAmendment?->toApi($viewer),
            'can' => [
                'approve' => $t->status === S::Pending && $isApprover,
                'reject' => $t->status === S::Pending && $isApprover,
                'edit' => $t->status === S::Draft && $isCreator,
                'submit' => $t->status === S::Draft && $isCreator,
                'delete' => $t->status === S::Draft && $isCreator,
                'withdraw' => $t->status === S::Pending && $isCreator,
                'amend' => $t->status === S::Approved && $t->type !== T::Reversal && !$t->superseded_by_id
                    && !$pendingAmendment && $viewer && $t->isParty($viewer),
            ],
            'created_at' => $t->created_at?->toIso8601String(),
            'updated_at' => $t->updated_at?->toIso8601String(),
        ];
    }
}
