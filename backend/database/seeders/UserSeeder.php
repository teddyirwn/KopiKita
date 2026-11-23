<?php

namespace Database\Seeders;

use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

class UserSeeder extends Seeder
{
    public function run(): void
    {
        $users = [
            [
                'name' => 'Budi Santoso (Pelanggan)',
                'email' => 'customer1@kopikita.test',
                'phone_number' => '081234567890',
                'password' => Hash::make('password'),
                'role' => 'customer',
                'outlet_id' => null,
                'is_active' => true,
            ],
            [
                'name' => 'Barista Sudirman',
                'email' => 'barista.sudirman@kopikita.test',
                'phone_number' => null,
                'password' => Hash::make('password'),
                'role' => 'barista',
                'outlet_id' => 1,
                'is_active' => true,
            ],
            [
                'name' => 'Barista Kuningan',
                'email' => 'barista.kuningan@kopikita.test',
                'phone_number' => null,
                'password' => Hash::make('password'),
                'role' => 'barista',
                'outlet_id' => 2,
                'is_active' => true,
            ],
            [
                'name' => 'Admin KopiKita',
                'email' => 'admin@kopikita.test',
                'phone_number' => null,
                'password' => Hash::make('password'),
                'role' => 'admin',
                'outlet_id' => null,
                'is_active' => true,
            ],
        ];

        foreach ($users as $user) {
            User::updateOrCreate(
                ['email' => $user['email']],
                $user
            );
        }
    }
}