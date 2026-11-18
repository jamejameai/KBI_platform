<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    /**
     * Reference data is always seeded. Demo data is only seeded outside
     * production. There is no default admin account: create one with
     * `php artisan kbi:create-admin you@example.com`.
     */
    public function run(): void
    {
        $this->call(ReferenceDataSeeder::class);

        if (! app()->isProduction() && ! app()->runningUnitTests()) {
            $this->call(DemoSeeder::class);
        }
    }
}
