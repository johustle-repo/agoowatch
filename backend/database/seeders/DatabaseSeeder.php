<?php

namespace Database\Seeders;

use App\Enums\Role;
use App\Models\User;
use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    /** Creates the first administrator from the environment. Demo data is separate: see DemoSeeder. */
    public function run(): void
    {
        ['name' => $name, 'email' => $email, 'password' => $password] = config('agoowatch.admin');
        if (! $email || ! $password) {
            $this->command?->warn('No administrator created: set ADMIN_EMAIL and ADMIN_PASSWORD in .env.');

            return;
        }
        if (strlen($password) < 10) {
            $this->command?->error('No administrator created: ADMIN_PASSWORD needs at least 10 characters.');

            return;
        }
        $user = User::firstOrNew(['email' => $email]);
        if (! $user->exists) {
            $user->forceFill(['name' => $name, 'password' => $password, 'role' => Role::Admin])->save();
        }
    }
}
