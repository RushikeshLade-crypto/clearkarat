<?php

namespace App\Domain;

/**
 * Wedding-deadline intelligence: a simple, explainable risk rule set for customer orders.
 * Levels: done, on_track, medium, high, overdue.
 */
final class DeadlineRisk
{
    public static function assess(
        ?string $dueDate,
        string $today,
        string $status,
        int $issuedMg,
        int $returnedMg,
        int $karigarOpenJobs
    ): array {
        if (in_array($status, ['completed', 'cancelled'], true)) {
            return ['level' => 'done', 'days_left' => null, 'progress' => 100, 'reason' => ucfirst($status) . '.'];
        }
        if ($dueDate === null) {
            return ['level' => 'on_track', 'days_left' => null, 'progress' => 0, 'reason' => 'No delivery date set.'];
        }

        $days = (int) floor((strtotime($dueDate) - strtotime($today)) / 86400);
        $progress = $issuedMg > 0 ? (int) min(100, round($returnedMg * 100 / $issuedMg)) : 0;

        if ($days < 0) {
            return ['level' => 'overdue', 'days_left' => $days, 'progress' => $progress, 'reason' => sprintf('Delivery date passed %d day(s) ago.', -$days)];
        }
        if ($issuedMg === 0 && $days <= 14) {
            return ['level' => 'high', 'days_left' => $days, 'progress' => 0, 'reason' => "Gold not issued yet and only {$days} day(s) left."];
        }
        if ($progress < 100 && $days <= 3) {
            return ['level' => 'high', 'days_left' => $days, 'progress' => $progress, 'reason' => "Only {$days} day(s) left and work is {$progress}% returned."];
        }
        if ($progress < 50 && $days <= 7) {
            return ['level' => 'high', 'days_left' => $days, 'progress' => $progress, 'reason' => "Less than half the work is back with {$days} day(s) left."];
        }
        if ($days <= 14 && ($progress === 0 || $karigarOpenJobs >= 4)) {
            $why = $karigarOpenJobs >= 4 ? "karigar has {$karigarOpenJobs} open jobs" : 'no work returned yet';
            return ['level' => 'medium', 'days_left' => $days, 'progress' => $progress, 'reason' => ucfirst($why) . ", {$days} day(s) left."];
        }

        return ['level' => 'on_track', 'days_left' => $days, 'progress' => $progress, 'reason' => "{$days} day(s) left."];
    }
}
