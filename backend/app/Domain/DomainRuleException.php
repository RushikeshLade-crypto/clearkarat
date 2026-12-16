<?php

namespace App\Domain;

/** Thrown when a business rule is broken. Rendered as HTTP 422 with the message. */
class DomainRuleException extends \RuntimeException
{
}
