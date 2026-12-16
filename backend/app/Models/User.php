<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable
{
    use HasApiTokens, HasFactory, Notifiable;

    public const JEWELLER = 'jeweller';
    public const KARIGAR = 'karigar';

    protected $fillable = [
        'name', 'name_local', 'phone', 'email', 'password', 'role',
        'business_name', 'city', 'language', 'profile_public', 'fcm_token',
    ];

    protected $hidden = ['password', 'remember_token', 'fcm_token'];

    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
            'profile_public' => 'boolean',
        ];
    }

    public function isJeweller(): bool
    {
        return $this->role === self::JEWELLER;
    }

    public function isKarigar(): bool
    {
        return $this->role === self::KARIGAR;
    }

    public function karigars(): BelongsToMany
    {
        return $this->belongsToMany(User::class, 'karigar_links', 'jeweller_id', 'karigar_id')
            ->withPivot(['status', 'default_wastage_percent'])->withTimestamps();
    }

    public function jewellers(): BelongsToMany
    {
        return $this->belongsToMany(User::class, 'karigar_links', 'karigar_id', 'jeweller_id')
            ->withPivot(['status', 'default_wastage_percent'])->withTimestamps();
    }

    /** IDs of the people this user works with (karigars for a jeweller, jewellers for a karigar). */
    public function partnerIds(): array
    {
        return ($this->isJeweller() ? $this->karigars() : $this->jewellers())
            ->pluck('users.id')->map(fn ($id) => (int) $id)->all();
    }

    public function isLinkedWith(int $otherUserId): bool
    {
        return in_array($otherUserId, $this->partnerIds(), true);
    }

    public function summary(): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'name_local' => $this->name_local,
            'role' => $this->role,
            'business_name' => $this->business_name,
            'phone' => $this->phone,
            'city' => $this->city,
        ];
    }
}
