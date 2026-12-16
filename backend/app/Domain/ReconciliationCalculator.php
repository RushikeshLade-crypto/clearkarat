<?php

namespace App\Domain;

/**
 * Monthly reconciliation for one jeweller-karigar pair, in fine-gold milligrams.
 * Pure function: feed it the opening balance and the approved entries of the period.
 */
final class ReconciliationCalculator
{
    /**
     * @param list<array{type:string, fine_mg:int, wastage_mg:int, allowed_wastage_mg:int, balance_effect_mg:int}> $entries
     */
    public static function compute(int $openingMg, array $entries): array
    {
        $issued = $returned = $wastage = $allowed = $excess = $adjust = 0;
        $net = 0;
        foreach ($entries as $e) {
            $net += (int) $e['balance_effect_mg'];
            switch ($e['type']) {
                case 'issue':
                    $issued += (int) $e['fine_mg'];
                    break;
                case 'return':
                    $returned += (int) $e['fine_mg'];
                    $wastage += (int) $e['wastage_mg'];
                    $allowed += (int) $e['allowed_wastage_mg'];
                    $excess += max(0, (int) $e['wastage_mg'] - (int) $e['allowed_wastage_mg']);
                    break;
                default:
                    $adjust += (int) $e['balance_effect_mg'];
            }
        }
        $closing = $openingMg + $net;

        $notes = [];
        if ($closing > 0) {
            $action = 'karigar_returns';
            $equiv22 = (int) round($closing * 1000 / 916);
            $notes[] = sprintf(
                'Karigar holds %s g fine gold (about %s g of 22K). Settle by returning it, or both agree to carry it forward.',
                Weight::format($closing),
                Weight::format($equiv22)
            );
        } elseif ($closing < 0) {
            $action = 'jeweller_credits';
            $notes[] = sprintf('Karigar has returned %s g fine gold more than issued. Jeweller credits the karigar.', Weight::format(-$closing));
        } else {
            $action = 'settled';
            $notes[] = 'Account fully settled. Nothing to carry forward.';
        }
        if ($excess > 0) {
            $notes[] = sprintf('Wastage claimed is %s g above the agreed rate. Discuss before both parties sign.', Weight::format($excess));
        }
        if ($adjust !== 0) {
            $notes[] = sprintf('Includes %s g of mutually approved corrections.', Weight::format($adjust));
        }

        return [
            'opening_mg' => $openingMg,
            'issued_mg' => $issued,
            'returned_mg' => $returned,
            'wastage_mg' => $wastage,
            'allowed_wastage_mg' => $allowed,
            'excess_wastage_mg' => $excess,
            'adjustments_mg' => $adjust,
            'closing_mg' => $closing,
            'entries' => count($entries),
            'proposal' => [
                'action' => $action,
                'amount_mg' => abs($closing),
                'notes' => $notes,
            ],
        ];
    }
}
