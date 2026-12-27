<?php

namespace App\Services;

use App\Enums\FloodStatus;
use App\Models\Sensor;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use RuntimeException;
use Throwable;

/** Copies new entries from devices/{id}/history in Firebase Realtime Database into MySQL. Never writes to Firebase. */
class FirebaseImporter
{
    private const PAGE = 1000;

    private const MAX_PAGES = 5;

    /** Before its clock is set, the device writes dates from 2025 or earlier. */
    private const FIRST_YEAR = 2026;

    public function __construct(private FloodStatusService $flood) {}

    /** @return array{read: int, saved: int, invalid: int} */
    public function import(Sensor $sensor): array
    {
        if ($sensor->is_demo || ! $sensor->firebase_device) {
            throw new RuntimeException('Only real sensors linked to a Firebase device can be imported.');
        }
        $total = ['read' => 0, 'saved' => 0, 'invalid' => 0];
        for ($page = 0; $page < self::MAX_PAGES; $page++) {
            $cursor = $sensor->firebase_cursor;
            $entries = $this->fetch($sensor->firebase_device, $cursor);
            $full = count($entries) >= self::PAGE;
            unset($entries[$cursor ?? '']);
            if ($entries === []) {
                break;
            }
            foreach ($this->store($sensor, $cursor, $entries) as $name => $count) {
                $total[$name] += $count;
            }
            $sensor->refresh();
            if (! $full) {
                break;
            }
        }

        return $total;
    }

    /** @return array<string, mixed> entries in the order they were written */
    private function fetch(string $device, ?string $cursor): array
    {
        $base = config('agoowatch.firebase.url');
        if (! $base) {
            throw new RuntimeException('FIREBASE_DATABASE_URL is not set.');
        }
        try {
            $response = Http::acceptJson()->connectTimeout(5)->timeout(20)->retry(2, 500, throw: false)
                ->get(rtrim($base, '/').'/devices/'.rawurlencode($device).'/history.json', array_filter([
                    'orderBy' => '"$key"',
                    'startAt' => $cursor === null ? null : json_encode($cursor),
                    'limitToFirst' => self::PAGE,
                    'auth' => config('agoowatch.firebase.secret'),
                ]));
        } catch (Throwable) {
            // The original message can contain the URL, and so the secret.
            throw new RuntimeException('Firebase could not be reached.');
        }
        if (! $response->successful()) {
            throw new RuntimeException("Firebase refused the request (HTTP {$response->status()}). Check the address, the database rules and FIREBASE_DATABASE_SECRET.");
        }
        $entries = $response->json() ?? [];
        if (! is_array($entries)) {
            throw new RuntimeException('Firebase returned unexpected data.');
        }
        ksort($entries, SORT_STRING);

        return $entries;
    }

    private function store(Sensor $sensor, ?string $cursor, array $entries): array
    {
        return DB::transaction(function () use ($sensor, $cursor, $entries) {
            $count = ['read' => 0, 'saved' => 0, 'invalid' => 0];
            $sensor = Sensor::lockForUpdate()->findOrFail($sensor->id);
            if ($sensor->firebase_cursor !== $cursor) {
                return $count; // Another run already handled this page.
            }
            $last = $sensor->readings()->latest('recorded_at')->first();
            $lastAt = $last?->recorded_at;
            $lastState = $last?->device_state;

            foreach ($entries as $entry) {
                $count['read']++;
                $at = is_array($entry) ? $this->time($entry['timestamp'] ?? null) : null;
                if ($at === null) {
                    $count['invalid']++;

                    continue;
                }
                $state = $this->text($entry['flood'] ?? null) ?? 'NOT REPORTED';
                // The device writes every few seconds. Keep every change, and otherwise one reading per interval.
                if ($lastAt && $state === $lastState && abs($lastAt->diffInSeconds($at)) < config('agoowatch.firebase.keep_seconds')) {
                    continue;
                }
                $reading = $sensor->readings()->firstOrCreate(['recorded_at' => $at], [
                    'device_state' => $state,
                    'status' => FloodStatus::fromDeviceState($state),
                    'temperature_c' => $this->number($entry['temperature'] ?? null, -40, 85),
                    'humidity_percent' => $this->number($entry['humidity'] ?? null, 0, 100),
                    'rain' => $this->text($entry['rain'] ?? null),
                    'wind_direction' => $this->text($entry['wind_direction'] ?? null),
                    'wind_speed' => $this->number($entry['wind_speed'] ?? null, 0, 200),
                    'is_demo' => false,
                ]);
                $count['saved'] += (int) $reading->wasRecentlyCreated;
                [$lastAt, $lastState] = [$at, $state];
            }

            $sensor->forceFill([
                'firebase_cursor' => (string) array_key_last($entries),
                'last_seen_at' => $lastAt ? max($lastAt, $sensor->last_seen_at) : $sensor->last_seen_at,
            ])->save();
            if ($sensor->is_active) {
                $this->flood->refresh($sensor);
            }

            return $count;
        });
    }

    /**
     * The device's "timestamp" text is Philippine time. Its "ts" number is not used, because the
     * firmware adds 8 hours to it, which makes it wrong as a Unix time.
     */
    private function time(mixed $value): ?CarbonImmutable
    {
        if (! is_string($value) || ! preg_match('/^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$/', $value)) {
            return null;
        }
        $time = CarbonImmutable::createFromFormat('Y-m-d H:i:s', $value, 'Asia/Manila');
        if ($time->format('Y-m-d H:i:s') !== $value || $time->year < self::FIRST_YEAR || $time->gt(now()->addMinutes(5))) {
            return null;
        }

        return $time->utc();
    }

    private function text(mixed $value): ?string
    {
        return is_string($value) && trim($value) !== '' ? mb_substr(trim($value), 0, 40) : null;
    }

    private function number(mixed $value, float $min, float $max): ?float
    {
        return is_numeric($value) && $value >= $min && $value <= $max ? round((float) $value, 2) : null;
    }
}
