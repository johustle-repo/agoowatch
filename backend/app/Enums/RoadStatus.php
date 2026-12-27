<?php

namespace App\Enums;

enum RoadStatus: string
{
    case Clear = 'clear';
    case PotentiallyUnsafe = 'potentially_unsafe';
    case Impassable = 'impassable';
    case Unknown = 'unknown';

    public function label(): string
    {
        return match ($this) {
            self::Clear => 'No hazard detected',
            self::PotentiallyUnsafe => 'Potentially unsafe',
            self::Impassable => 'Reported impassable',
            self::Unknown => 'Unknown',
        };
    }

    public function isAffected(): bool
    {
        return $this === self::PotentiallyUnsafe || $this === self::Impassable;
    }
}
