<?php

namespace App\Domain;

/** Purity is stored as fineness in parts per thousand (916 = 22K). */
final class Purity
{
    private const KARAT_TO_FINENESS = [
        24 => 999, 23 => 958, 22 => 916, 21 => 875, 20 => 833,
        18 => 750, 16 => 667, 14 => 585, 10 => 417, 9 => 375,
    ];

    /** Accepts a karat value (1-24) or a fineness value (100-999). */
    public static function toFineness(int|float|string|null $value): int
    {
        if ($value === null || $value === '') {
            throw new DomainRuleException('Purity is required (karat like 22 or fineness like 916).');
        }
        $raw = strtoupper(trim((string) $value));
        $raw = preg_replace('/\s*(K|KT|KARAT|CARAT)$/', '', $raw);
        if (!is_numeric($raw)) {
            throw new DomainRuleException("Invalid purity: {$value}");
        }
        $n = (float) $raw;

        if ($n > 0 && $n <= 24) {
            $k = (int) round($n);
            if (abs($n - $k) < 0.001 && isset(self::KARAT_TO_FINENESS[$k])) {
                return self::KARAT_TO_FINENESS[$k];
            }

            return (int) round($n / 24 * 1000);
        }
        if ($n >= 100 && $n <= 999) {
            return (int) round($n);
        }

        throw new DomainRuleException("Purity out of range: {$value}");
    }

    public static function label(int $fineness): string
    {
        $karat = array_search($fineness, self::KARAT_TO_FINENESS, true);
        if ($karat !== false) {
            return "{$karat}K ({$fineness})";
        }

        return number_format($fineness / 1000 * 24, 1) . "K ({$fineness})";
    }
}
