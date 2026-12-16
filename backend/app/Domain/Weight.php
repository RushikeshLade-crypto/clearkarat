<?php

namespace App\Domain;

/**
 * All gold weights are stored as integer milligrams to avoid floating-point drift.
 * 1 g = 1000 mg. Fine weight = gross weight x fineness / 1000 (rounded half-up).
 */
final class Weight
{
    public static function gramsToMg(int|float|string|null $grams): int
    {
        if ($grams === null || $grams === '') {
            return 0;
        }
        if (is_string($grams)) {
            $grams = trim(str_replace(',', '.', $grams));
            if (!is_numeric($grams)) {
                throw new DomainRuleException("Invalid weight: {$grams}");
            }
        }
        $mg = (int) round(((float) $grams) * 1000);
        if ($mg < 0) {
            throw new DomainRuleException('Weight cannot be negative.');
        }

        return $mg;
    }

    public static function mgToGrams(int $mg): float
    {
        return round($mg / 1000, 3);
    }

    public static function format(int $mg): string
    {
        return number_format($mg / 1000, 3, '.', '');
    }

    public static function fineMg(int $grossMg, int $fineness): int
    {
        if ($fineness < 1 || $fineness > 999) {
            throw new DomainRuleException('Fineness must be between 1 and 999.');
        }

        return intdiv($grossMg * $fineness + 500, 1000);
    }

    /** Percent may have up to 2 decimals, e.g. 2.50 %. Rounded half-up to mg. */
    public static function percentOf(int $mg, float|string $percent): int
    {
        $basisPoints = (int) round(((float) $percent) * 100); // 2.5 % => 250 bp

        return intdiv($mg * $basisPoints + 5000, 10000);
    }
}
