<?php

namespace Database\Seeders;

use App\Models\Outlet;
use Illuminate\Database\Seeder;

class OutletSeeder extends Seeder
{
    public function run(): void
    {
        $outlets = [
            [
                'id' => 1,
                'code' => 'OUT-01',
                'name' => 'KopiKita Sudirman Plaza',
                'location_detail' => 'Lobby Utara, Gedung Sudirman Plaza',
                'open_time' => '07:00:00',
                'close_time' => '17:00:00',
                'is_active' => true,
            ],
            [
                'id' => 2,
                'code' => 'OUT-02',
                'name' => 'KopiKita Kuningan Tower',
                'location_detail' => 'Lt. 2 Food Promenade, Menara Kuningan',
                'open_time' => '07:00:00',
                'close_time' => '17:00:00',
                'is_active' => true,
            ],
            [
                'id' => 3,
                'code' => 'OUT-03',
                'name' => 'KopiKita SCBD Hub',
                'location_detail' => 'Lt. Mezzanine, Gedung SCBD Office Hub',
                'open_time' => '07:00:00',
                'close_time' => '17:00:00',
                'is_active' => true,
            ],
        ];

        foreach ($outlets as $outlet) {
            Outlet::updateOrCreate(
                ['code' => $outlet['code']],
                $outlet
            );
        }
    }
}