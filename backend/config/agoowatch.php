<?php

return [
    // Readings older than this no longer prove that conditions are normal.
    'stale_minutes' => (int) env('AGOOWATCH_STALE_MINUTES', 60),
    // A staff "passable" report is trusted for this long. Hazard reports stay until replaced.
    'passable_report_hours' => (int) env('AGOOWATCH_PASSABLE_REPORT_HOURS', 6),
    'max_water_level_cm' => (int) env('AGOOWATCH_MAX_WATER_LEVEL_CM', 2000),
    // Road ends closer than this are treated as joined.
    'join_tolerance_m' => 50,
    // OSRM server used only when an administrator draws a road. Empty turns the feature off.
    'routing_url' => env('AGOOWATCH_ROUTING_URL', 'https://router.project-osrm.org'),
    // Optional: copy readings from devices that still write to Firebase Realtime Database.
    'firebase' => [
        'url' => env('FIREBASE_DATABASE_URL'),
        // Needed once the Firebase rules no longer allow public reads.
        'secret' => env('FIREBASE_DATABASE_SECRET'),
        // Unchanged readings closer together than this are not stored. 0 keeps everything.
        'keep_seconds' => (int) env('FIREBASE_KEEP_SECONDS', 60),
    ],
    'poll_seconds' => 30,
    'display_timezone' => 'Asia/Manila',
    // Map starting view only: the municipality of Agoo.
    'map_center' => [16.322, 120.367],
    'app' => [
        // Google Play link. It replaces the file below once the app is in the store.
        'store_url' => env('AGOOWATCH_APP_STORE_URL'),
        // Android app inside public/. The download appears only while this file exists.
        'file' => 'downloads/agoowatch.apk',
    ],
    'admin' => [
        'name' => env('ADMIN_NAME', 'Administrator'),
        'email' => env('ADMIN_EMAIL'),
        'password' => env('ADMIN_PASSWORD'),
    ],
];
