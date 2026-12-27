<?php

namespace App\Services;

/** Where people can get the mobile app, or null while there is nothing to offer. */
class MobileApp
{
    /** @return array{url: string, label: string, detail: string, is_file: bool}|null */
    public function download(): ?array
    {
        if ($store = config('agoowatch.app.store_url')) {
            return ['url' => $store, 'label' => 'Get it on Google Play', 'detail' => 'For Android phones and tablets.', 'is_file' => false];
        }
        $file = config('agoowatch.app.file');
        if (! is_file(public_path($file))) {
            return null;
        }
        $size = max(1, (int) round(filesize(public_path($file)) / 1048576));

        return [
            // The time makes browsers fetch a replaced file again.
            'url' => asset($file).'?v='.filemtime(public_path($file)),
            'label' => 'Download for Android',
            'detail' => app()->isLocal()
                ? "Preview file, $size MB. It works only in the Android emulator on this computer."
                : "$size MB. Android may ask you to allow installs from your browser.",
            'is_file' => true,
        ];
    }
}
