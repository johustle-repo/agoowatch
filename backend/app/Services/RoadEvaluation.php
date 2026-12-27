<?php

namespace App\Services;

use App\Enums\RoadStatus;
use Carbon\CarbonInterface;

final readonly class RoadEvaluation
{
    /** @param bool $verifiedPassable strong enough evidence to send travellers down this road */
    public function __construct(
        public RoadStatus $status,
        public string $reason,
        public bool $verifiedPassable = false,
        public ?CarbonInterface $asOf = null,
    ) {}
}
