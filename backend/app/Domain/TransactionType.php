<?php

namespace App\Domain;

/**
 * Balance effect is measured in fine-gold milligrams held by the karigar.
 *  issue    : jeweller hands gold to karigar          => +fine
 *  return   : karigar hands back work + wastage claim => -(fine + wastage)
 *  reversal : system entry that cancels an approved entry during an amendment
 */
enum TransactionType: string
{
    case Issue = 'issue';
    case Return = 'return';
    case Reversal = 'reversal';

    public function balanceEffect(int $fineMg, int $wastageMg = 0): int
    {
        return match ($this) {
            self::Issue => $fineMg,
            self::Return => -($fineMg + $wastageMg),
            self::Reversal => throw new DomainRuleException('Reversal effect is derived from the reversed entry.'),
        };
    }

    public function isUserCreatable(): bool
    {
        return $this !== self::Reversal;
    }
}
