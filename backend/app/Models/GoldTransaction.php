<?php

namespace App\Models;

use App\Domain\DomainRuleException;
use App\Domain\TransactionStatus;
use App\Domain\TransactionType;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class GoldTransaction extends Model
{
    /** Fields sealed into the hash chain. Must match the DB trigger list. */
    public const SEALED = [
        'code', 'jeweller_id', 'karigar_id', 'job_order_id', 'type', 'status', 'gross_mg', 'fineness',
        'fine_mg', 'wastage_mg', 'allowed_wastage_mg', 'balance_effect_mg', 'reverses_id', 'amends_id', 'notes',
        'created_by', 'approved_by', 'approved_at', 'sequence', 'prev_hash', 'entry_hash',
    ];

    protected $guarded = ['id'];

    protected function casts(): array
    {
        return [
            'type' => TransactionType::class,
            'status' => TransactionStatus::class,
            'gross_mg' => 'integer',
            'fineness' => 'integer',
            'fine_mg' => 'integer',
            'wastage_mg' => 'integer',
            'allowed_wastage_mg' => 'integer',
            'balance_effect_mg' => 'integer',
            'sequence' => 'integer',
            'approved_at' => 'datetime',
            // integer casts keep hash payloads identical across SQLite / PostgreSQL drivers
            'jeweller_id' => 'integer',
            'karigar_id' => 'integer',
            'job_order_id' => 'integer',
            'created_by' => 'integer',
            'approved_by' => 'integer',
            'reverses_id' => 'integer',
            'amends_id' => 'integer',
            'superseded_by_id' => 'integer',
        ];
    }

    protected static function booted(): void
    {
        // Application-level guard (the database trigger is the second line of defence).
        static::updating(function (GoldTransaction $tx) {
            if ($tx->getOriginal('status') === TransactionStatus::Approved) {
                $dirty = array_intersect(array_keys($tx->getDirty()), self::SEALED);
                if ($dirty) {
                    throw new DomainRuleException('Approved transactions cannot be changed. Request an amendment instead.');
                }
            }
        });
        static::deleting(function (GoldTransaction $tx) {
            if ($tx->status === TransactionStatus::Approved) {
                throw new DomainRuleException('Approved transactions cannot be deleted.');
            }
        });
    }

    public function jeweller(): BelongsTo
    {
        return $this->belongsTo(User::class, 'jeweller_id');
    }

    public function karigar(): BelongsTo
    {
        return $this->belongsTo(User::class, 'karigar_id');
    }

    public function creator(): BelongsTo
    {
        return $this->belongsTo(User::class, 'created_by');
    }

    public function approver(): BelongsTo
    {
        return $this->belongsTo(User::class, 'approved_by');
    }

    public function jobOrder(): BelongsTo
    {
        return $this->belongsTo(JobOrder::class);
    }

    public function amendments(): HasMany
    {
        return $this->hasMany(AmendmentRequest::class);
    }

    public function isParty(User $user): bool
    {
        return $user->id === $this->jeweller_id || $user->id === $this->karigar_id;
    }

    /** The party who must approve: whoever did not create the entry. */
    public function approverId(): int
    {
        return $this->created_by === $this->jeweller_id ? $this->karigar_id : $this->jeweller_id;
    }

    public function counterpartyOf(User $user): int
    {
        return $user->id === $this->jeweller_id ? $this->karigar_id : $this->jeweller_id;
    }

    public function qrPayload(): string
    {
        return "CLEARKARAT|{$this->code}|{$this->qr_token}";
    }

    /** Exact data sealed into the hash chain. */
    public function hashPayload(): array
    {
        return [
            'code' => $this->code,
            'jeweller_id' => $this->jeweller_id,
            'karigar_id' => $this->karigar_id,
            'job_order_id' => $this->job_order_id,
            'type' => $this->type->value,
            'gross_mg' => $this->gross_mg,
            'fineness' => $this->fineness,
            'fine_mg' => $this->fine_mg,
            'wastage_mg' => $this->wastage_mg,
            'allowed_wastage_mg' => $this->allowed_wastage_mg,
            'balance_effect_mg' => $this->balance_effect_mg,
            'reverses_id' => $this->reverses_id,
            'amends_id' => $this->amends_id,
            'notes' => $this->notes,
            'created_by' => $this->created_by,
            'approved_by' => $this->approved_by,
            'approved_at' => $this->approved_at?->format('Y-m-d H:i:s'),
            'sequence' => $this->sequence,
        ];
    }
}
