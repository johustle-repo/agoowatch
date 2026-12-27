<?php

namespace App\Enums;

enum FloodStatus: string
{
    case Normal = 'normal';
    case Alert = 'alert';
    case Critical = 'critical';
    /** A reading exists but no threshold is configured. */
    case Unclassified = 'unclassified';
    /** No reading, a sensor fault, or a Normal reading that is too old to rely on. */
    case Unknown = 'unknown';

    /**
     * Flood text sent by the AgooWatch switch device. NORMAL means only its lowest switch is wet.
     * Anything else, including INVALID FLOOD SEQUENCE, is a fault and proves nothing.
     */
    public static function fromDeviceState(string $state): self
    {
        return match (strtoupper(trim($state))) {
            'NO FLOOD', 'NORMAL' => self::Normal,
            'WARNING' => self::Alert,
            'CRITICAL', 'DANGER' => self::Critical,
            default => self::Unknown,
        };
    }

    public function label(): string
    {
        return match ($this) {
            self::Normal => 'Normal',
            self::Alert => 'Alert',
            self::Critical => 'Critical',
            self::Unclassified => 'Not classified',
            self::Unknown => 'Unknown',
        };
    }

    public function isHazard(): bool
    {
        return $this === self::Alert || $this === self::Critical;
    }

    public function reaches(self $threshold): bool
    {
        return $this === self::Critical || ($this === self::Alert && $threshold === self::Alert);
    }
}
