<?php

namespace App\Console\Commands;

use App\Models\RoadSegment;
use App\Services\RoadStatusService;
use Illuminate\Console\Command;

class RefreshRoadStatus extends Command
{
    protected $signature = 'agoowatch:refresh';

    protected $description = 'Log road status changes caused by readings or reports going out of date';

    public function handle(RoadStatusService $roads): int
    {
        $roads->syncMany(RoadSegment::withEvidence()->get());

        return self::SUCCESS;
    }
}
