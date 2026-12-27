<?php

use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

// Works from one cron entry running "php artisan schedule:run". The commands run inside that
// process, because shared hosting often forbids PHP from starting other programs.
$run = fn (string $command) => Schedule::call(fn () => Artisan::call($command))->name($command);

$run('agoowatch:refresh')->everyFiveMinutes();
$run('agoowatch:firebase-import')->everyMinute()->withoutOverlapping(10);
$run('sanctum:prune-expired --hours=24')->daily();
