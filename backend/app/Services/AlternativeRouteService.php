<?php

namespace App\Services;

use App\Enums\RoadStatus;
use App\Models\AlternativeRoute;
use App\Models\RoadSegment;

class AlternativeRouteService
{
    public function __construct(private RoadStatusService $roads) {}

    /** @return array{state: string, message: string, routes: list<array>} */
    public function recommend(RoadSegment $road): array
    {
        $status = $this->roads->evaluate($road)->status;
        if ($status === RoadStatus::Clear) {
            return $this->result('not_needed', 'No hazard is currently detected on this road.');
        }
        if ($status === RoadStatus::Unknown) {
            return $this->result('unknown', 'There is not enough current data to assess this road or recommend an alternative.');
        }

        $routes = $road->alternatives()->whereNotNull('verified_at')->with([
            'segments.sensor.latestReading', 'segments.sensor.threshold', 'segments.latestReport',
        ])->get()->filter(fn (AlternativeRoute $route) => $this->isUsable($road, $route))
            ->map(function (AlternativeRoute $route) use ($road) {
                $path = $this->connectedPath($road, $route->segments->all());

                return [
                    'id' => $route->id,
                    'name' => $route->name,
                    'roads' => $route->segments->pluck('name')->all(),
                    'geometry' => $path,
                    'distance_m' => (int) round($this->length($path)),
                    'verified_at' => $route->verified_at->toIso8601ZuluString(),
                    'is_demo' => $road->is_demo,
                ];
            })->sortBy('distance_m')->values()->all();

        return $routes === []
            ? $this->result('none_verified', 'No verified alternative route is available right now.')
            : $this->result('available', 'These routes have been verified and show no hazard in current data. Conditions can change, so follow local authorities.', $routes);
    }

    private function isUsable(RoadSegment $road, AlternativeRoute $route): bool
    {
        return $this->connectedPath($road, $route->segments->all()) !== null
            && $route->segments->every(fn (RoadSegment $segment) => $segment->is_demo === $road->is_demo
                && $this->roads->evaluate($segment)->verifiedPassable);
    }

    /**
     * Joins the segments into one path from one end of the affected road to the other.
     *
     * @param  list<RoadSegment>  $segments
     * @return list<array{0: float, 1: float}>|null null when the roads do not connect
     */
    public function connectedPath(RoadSegment $road, array $segments): ?array
    {
        if ($segments === []) {
            return null;
        }
        $start = $road->geometry[0];
        $end = $road->geometry[count($road->geometry) - 1];

        return $this->walk($start, $end, $segments) ?? $this->walk($end, $start, $segments);
    }

    private function walk(array $from, array $to, array $segments): ?array
    {
        // Starting and ending on the affected road leaves no gaps in the drawn line.
        $path = [$from];
        $position = $from;
        foreach ($segments as $segment) {
            $points = $segment->geometry;
            if ($this->distance($position, $points[count($points) - 1]) < $this->distance($position, $points[0])) {
                $points = array_reverse($points);
            }
            if (! $this->joined($position, $points[0])) {
                return null;
            }
            foreach ($points as $point) {
                $this->append($path, $point);
            }
            $position = $points[count($points) - 1];
        }

        if (! $this->joined($position, $to)) {
            return null;
        }
        $this->append($path, $to);

        return $path;
    }

    private function append(array &$path, array $point): void
    {
        if ($path[count($path) - 1] != $point) {
            $path[] = $point;
        }
    }

    private function joined(array $a, array $b): bool
    {
        return $this->distance($a, $b) <= config('agoowatch.join_tolerance_m');
    }

    private function length(array $path): float
    {
        $total = 0;
        for ($i = 1; $i < count($path); $i++) {
            $total += $this->distance($path[$i - 1], $path[$i]);
        }

        return $total;
    }

    /** Great-circle distance in metres. */
    private function distance(array $a, array $b): float
    {
        [$lat1, $lng1, $lat2, $lng2] = array_map('deg2rad', [$a[0], $a[1], $b[0], $b[1]]);
        $h = sin(($lat2 - $lat1) / 2) ** 2 + cos($lat1) * cos($lat2) * sin(($lng2 - $lng1) / 2) ** 2;

        return 2 * 6371000 * asin(min(1, sqrt($h)));
    }

    private function result(string $state, string $message, array $routes = []): array
    {
        return compact('state', 'message', 'routes');
    }
}
