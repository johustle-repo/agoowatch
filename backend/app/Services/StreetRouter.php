<?php

namespace App\Services;

use Illuminate\Support\Facades\Http;
use RuntimeException;
use Throwable;

/** Turns a few points on a map into a line that follows real streets, using an OSRM server. */
class StreetRouter
{
    /**
     * @param  list<array{0: float, 1: float}>  $points
     * @return array{geometry: list<array{0: float, 1: float}>, distance_m: int, furthest_move_m: int}
     */
    public function follow(array $points): array
    {
        $base = config('agoowatch.routing_url');
        if (! $base) {
            throw new RuntimeException('Street following is turned off on this server.');
        }
        $coordinates = implode(';', array_map(fn ($p) => "{$p[1]},{$p[0]}", $points));
        try {
            $json = Http::acceptJson()->withUserAgent('AgooWatch')->connectTimeout(5)->timeout(10)->retry(2, 500, throw: false)
                ->get(rtrim($base, '/')."/route/v1/driving/$coordinates", ['overview' => 'full', 'geometries' => 'geojson'])->json();
        } catch (Throwable) {
            throw new RuntimeException('The street service could not be reached. Try again in a moment.');
        }
        $line = $json['routes'][0]['geometry']['coordinates'] ?? null;
        if (($json['code'] ?? null) !== 'Ok' || ! is_array($line)) {
            throw new RuntimeException('No street route was found between these points.');
        }

        $geometry = [];
        foreach ($line as $pair) {
            $point = [round((float) $pair[1], 6), round((float) $pair[0], 6)];
            if ($point !== end($geometry)) {
                $geometry[] = $point;
            }
        }
        if (count($geometry) < 2 || count($geometry) > 500) {
            throw new RuntimeException('This road is too long or too short. Split it into smaller roads.');
        }

        return [
            'geometry' => $geometry,
            'distance_m' => (int) round($json['routes'][0]['distance'] ?? 0),
            // How far the service moved a point to reach a street.
            'furthest_move_m' => (int) round(max([0, ...array_column($json['waypoints'] ?? [], 'distance')])),
        ];
    }
}
