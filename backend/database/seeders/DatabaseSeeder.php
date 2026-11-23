<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        $this->call([
            OutletSeeder::class,
            CategorySeeder::class,
            MenuSeeder::class,
            OutletMenuSeeder::class,
            UserSeeder::class,
        ]);
    }
}