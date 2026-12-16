<?php

namespace App\Models;

use App\Domain\DeadlineRisk;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/** A customer order (e.g. a wedding necklace) given to one karigar, with an agreed wastage rate. */
class JobOrder extends Model
{
    protected $fillable = [
        'code', 'jeweller_id', 'karigar_id', 'customer_name', 'customer_phone', 'item_description',
        'occasion', 'due_date', 'agreed_wastage_percent', 'expected_weight_mg', 'status', 'completed_at',
    ];

    protected function casts(): array
    {
        return [
            'due_date' => 'date',
            'completed_at' => 'datetime',
            'agreed_wastage_percent' => 'decimal:2',
            'expected_weight_mg' => 'integer',
            'jeweller_id' => 'integer',
            'karigar_id' => 'integer',
        ];
    }

    public function jeweller(): BelongsTo
    {
        return $this->belongsTo(User::class, 'jeweller_id');
    }

    public function karigar(): BelongsTo
    {
        return $this->belongsTo(User::class, 'karigar_id');
    }

    public function transactions(): HasMany
    {
        return $this->hasMany(GoldTransaction::class);
    }

    /** Fine gold issued / returned against this job (approved entries only, corrections applied). */
    public function progressMg(): array
    {
        $rows = $this->transactions()->where('status', 'approved')->whereNull('superseded_by_id')
            ->whereIn('type', ['issue', 'return'])
            ->selectRaw('type, SUM(fine_mg) as fine')->groupBy('type')->pluck('fine', 'type');

        return ['issued' => (int) ($rows['issue'] ?? 0), 'returned' => (int) ($rows['return'] ?? 0)];
    }

    public function risk(?int $karigarOpenJobs = null): array
    {
        $p = $this->progressMg();
        $open = $karigarOpenJobs ?? JobOrder::where('karigar_id', $this->karigar_id)->where('status', 'open')->count();

        return DeadlineRisk::assess(
            $this->due_date?->toDateString(),
            now()->toDateString(),
            $this->status,
            $p['issued'],
            $p['returned'],
            $open
        ) + ['issued_g' => $p['issued'] / 1000, 'returned_g' => $p['returned'] / 1000];
    }

    public function toApi(bool $withRisk = true): array
    {
        $data = [
            'id' => $this->id,
            'code' => $this->code,
            'customer_name' => $this->customer_name,
            'customer_phone' => $this->customer_phone,
            'item_description' => $this->item_description,
            'occasion' => $this->occasion,
            'due_date' => $this->due_date?->toDateString(),
            'agreed_wastage_percent' => (float) $this->agreed_wastage_percent,
            'expected_weight_g' => $this->expected_weight_mg !== null ? $this->expected_weight_mg / 1000 : null,
            'status' => $this->status,
            'completed_at' => $this->completed_at?->toIso8601String(),
            'jeweller' => $this->jeweller?->summary(),
            'karigar' => $this->karigar?->summary(),
        ];
        if ($withRisk) {
            $data['risk'] = $this->risk();
        }

        return $data;
    }
}
