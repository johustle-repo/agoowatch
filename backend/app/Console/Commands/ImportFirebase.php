<?php

namespace App\Console\Commands;

use App\Models\Sensor;
use App\Services\FirebaseImporter;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Log;
use RuntimeException;

class ImportFirebase extends Command
{
    protected $signature = 'agoowatch:firebase-import';

    protected $description = 'Copy new readings from Firebase into the database for every linked sensor';

    public function handle(FirebaseImporter $importer): int
    {
        $failed = false;
        foreach (Sensor::whereNotNull('firebase_device')->where('is_demo', false)->get() as $sensor) {
            try {
                $r = $importer->import($sensor);
                $this->info("{$sensor->code}: {$r['read']} read, {$r['saved']} saved, {$r['invalid']} without a valid time.");
            } catch (RuntimeException $e) {
                $failed = true;
                $this->error("{$sensor->code}: {$e->getMessage()}");
                Log::warning("Firebase import failed for {$sensor->code}: {$e->getMessage()}");
            }
        }

        return $failed ? self::FAILURE : self::SUCCESS;
    }
}
