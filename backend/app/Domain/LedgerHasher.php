<?php

namespace App\Domain;

/**
 * Tamper-evident ledger: every approved entry stores sha256(prev_hash | canonical_json(payload)).
 * Changing any sealed value, deleting an entry or reordering entries breaks every later hash.
 */
final class LedgerHasher
{
    public const GENESIS = '0000000000000000000000000000000000000000000000000000000000000000';

    public static function canonical(array $payload): string
    {
        $sort = function (array $a) use (&$sort): array {
            ksort($a);
            foreach ($a as $k => $v) {
                if (is_array($v)) {
                    $a[$k] = $sort($v);
                }
            }

            return $a;
        };

        return json_encode($sort($payload), JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR);
    }

    public static function hash(array $payload, string $prevHash): string
    {
        return hash('sha256', $prevHash . '|' . self::canonical($payload));
    }

    /**
     * @param list<array{payload: array, prev_hash: ?string, entry_hash: ?string, sequence: ?int}> $entries ordered by sequence
     * @return array{valid: bool, checked: int, broken_at: ?int, reason: ?string}
     */
    public static function verify(array $entries): array
    {
        $expectedPrev = self::GENESIS;
        $expectedSeq = 1;
        foreach ($entries as $i => $e) {
            $seq = $e['sequence'] ?? null;
            if ($seq !== $expectedSeq) {
                return ['valid' => false, 'checked' => $i, 'broken_at' => $seq ?? $expectedSeq, 'reason' => 'Sequence gap: an entry is missing or out of order.'];
            }
            if (($e['prev_hash'] ?? null) !== $expectedPrev) {
                return ['valid' => false, 'checked' => $i, 'broken_at' => $seq, 'reason' => 'Link to previous entry does not match.'];
            }
            $recomputed = self::hash($e['payload'], $expectedPrev);
            if (!hash_equals($recomputed, (string) ($e['entry_hash'] ?? ''))) {
                return ['valid' => false, 'checked' => $i, 'broken_at' => $seq, 'reason' => 'Entry data was changed after approval.'];
            }
            $expectedPrev = $recomputed;
            $expectedSeq++;
        }

        return ['valid' => true, 'checked' => count($entries), 'broken_at' => null, 'reason' => null];
    }
}
