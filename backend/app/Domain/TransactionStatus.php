<?php

namespace App\Domain;

/**
 * Draft -> Pending -> Approved (immutable, sealed into the hash chain)
 *                  -> Rejected (terminal; create a fresh entry instead)
 * Pending -> Draft (creator withdraws before the other party acts)
 */
enum TransactionStatus: string
{
    case Draft = 'draft';
    case Pending = 'pending';
    case Approved = 'approved';
    case Rejected = 'rejected';

    /** @return list<self> */
    public function allowedNext(): array
    {
        return match ($this) {
            self::Draft => [self::Pending],
            self::Pending => [self::Approved, self::Rejected, self::Draft],
            self::Approved, self::Rejected => [],
        };
    }

    public function canMoveTo(self $next): bool
    {
        return in_array($next, $this->allowedNext(), true);
    }

    public function assertCanMoveTo(self $next): void
    {
        if (!$this->canMoveTo($next)) {
            throw new DomainRuleException(
                "A {$this->value} transaction cannot become {$next->value}."
            );
        }
    }

    public function isLocked(): bool
    {
        return $this === self::Approved || $this === self::Rejected;
    }
}
