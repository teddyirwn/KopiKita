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

                // Butter Croissant habis di KopiKita Sudirman Plaza (id 1)
                if ($outlet->name === 'KopiKita Sudirman Plaza' && $menu->name === 'Butter Croissant') {
                    $isAvailable = false;
                }

                // Iced Matcha Latte habis di KopiKita Kuningan Tower (id 2)
                if ($outlet->name === 'KopiKita Kuningan Tower' && $menu->name === 'Iced Matcha Latte') {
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
