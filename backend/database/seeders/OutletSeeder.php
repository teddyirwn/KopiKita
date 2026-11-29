<?php

namespace Database\Seeders;

use App\Models\Outlet;
use Illuminate\Database\Seeder;

class OutletSeeder extends Seeder
{
    /** Alfabet kode outlet 6 karakter bebas karakter ambigu (0, O, 1, I, L). */
    private const CODE_CHARS = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

    public function run(): void
    {
        // id tetap eksplisit 1..3 karena UserSeeder mengacu outlet_id 1 dan 2.
        $outlets = [
            [
                'id' => 1,
                'name' => 'KopiKita Sudirman Plaza',
                'location_detail' => 'Lobby Utara, Gedung Sudirman Plaza',
                'open_time' => '07:00:00',
                'close_time' => '17:00:00',
                'is_active' => true,
            ],
            [
                'id' => 2,
                'name' => 'KopiKita Kuningan Tower',
                'location_detail' => 'Lt. 2 Food Promenade, Menara Kuningan',
                'open_time' => '07:00:00',
                'close_time' => '17:00:00',
                'is_active' => true,
            ],
            [
                'id' => 3,
                'name' => 'KopiKita SCBD Hub',
                'location_detail' => 'Lt. Mezzanine, Gedung SCBD Office Hub',
                'open_time' => '07:00:00',
                'close_time' => '17:00:00',
                'is_active' => true,
            ],
        ];

        foreach ($outlets as $outlet) {
            // Kode unik format OUT- + 6 karakter acak bebas-ambigu per run.
            Outlet::withTrashed()->updateOrCreate(
                ['id' => $outlet['id']],
                $outlet + ['code' => $this->generateUniqueCode()]
            );
        }
    }

    private function generateUniqueCode(): string
    {
        $max = strlen(self::CODE_CHARS) - 1;

        do {
            $code = 'OUT-';
            for ($i = 0; $i < 6; $i++) {
                $code .= self::CODE_CHARS[random_int(0, $max)];
            }
            // withTrashed(): baris soft-deleted tetap menempati unique index.
        } while (Outlet::withTrashed()->where('code', $code)->exists());

        return $code;
    }
}
