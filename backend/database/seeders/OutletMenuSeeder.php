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

                // Butter Croissant habis di OUT-01
                if ($outlet->code === 'OUT-01' && $menu->name === 'Butter Croissant') {
                    $isAvailable = false;
                }

                // Iced Matcha Latte habis di OUT-02
                if ($outlet->code === 'OUT-02' && $menu->name === 'Iced Matcha Latte') {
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
