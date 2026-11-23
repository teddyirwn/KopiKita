<?php

namespace Database\Seeders;

use App\Models\Menu;
use App\Models\Outlet;
use App\Models\OutletMenu;
use Illuminate\Database\Seeder;

class OutletMenuSeeder extends Seeder
{
    public function run(): void
    {
        $outlets = Outlet::all();
        $menus = Menu::all();

        foreach ($outlets as $outlet) {
            foreach ($menus as $menu) {
                $isAvailable = true;

                // MN-10 (Butter Croissant) habis di OUT-01
                if ($outlet->code === 'OUT-01' && $menu->code === 'MN-10') {
                    $isAvailable = false;
                }

                // MN-07 (Iced Matcha Latte) habis di OUT-02
                if ($outlet->code === 'OUT-02' && $menu->code === 'MN-07') {
                    $isAvailable = false;
                }

                OutletMenu::updateOrCreate(
                    [
                        'outlet_id' => $outlet->id,
                        'menu_id' => $menu->id,
                    ],
                    [
                        'is_available' => $isAvailable,
                    ]
                );
            }
        }
    }
}