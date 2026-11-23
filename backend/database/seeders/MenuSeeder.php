<?php

namespace Database\Seeders;

use App\Models\Menu;
use Illuminate\Database\Seeder;

class MenuSeeder extends Seeder
{
    public function run(): void
    {
        $menus = [
            // Kategori 1: Kopi Susu
            [
                'id' => 1,
                'category_id' => 1,
                'code' => 'MN-01',
                'name' => 'Es Kopi Susu Gula Aren',
                'description' => 'Espresso house blend, susu segar, dan gula aren organik.',
                'base_price' => 22000,
                'is_active' => true,
            ],
            [
                'id' => 2,
                'category_id' => 1,
                'code' => 'MN-02',
                'name' => 'Kopi Susu Pandan',
                'description' => 'Kopi susu creamy dengan sirup ekstrak pandan alami.',
                'base_price' => 24000,
                'is_active' => true,
            ],
            [
                'id' => 3,
                'category_id' => 1,
                'code' => 'MN-03',
                'name' => 'Kopi Susu Hazelnut',
                'description' => 'Perpaduan espresso, susu full cream, dan aroma hazelnut panggang.',
                'base_price' => 25000,
                'is_active' => true,
            ],

            // Kategori 2: Kopi Klasik
            [
                'id' => 4,
                'category_id' => 2,
                'code' => 'MN-04',
                'name' => 'Iced Americano',
                'description' => 'Double shot espresso dengan air dingin yang menyegarkan.',
                'base_price' => 18000,
                'is_active' => true,
            ],
            [
                'id' => 5,
                'category_id' => 2,
                'code' => 'MN-05',
                'name' => 'Hot Cappuccino',
                'description' => 'Espresso seimbang dengan steamed milk dan microfoam lembut.',
                'base_price' => 23000,
                'is_active' => true,
            ],
            [
                'id' => 6,
                'category_id' => 2,
                'code' => 'MN-06',
                'name' => 'Iced Cafe Latte',
                'description' => 'Double shot espresso dengan susu segar dingin tanpa pemanis.',
                'base_price' => 24000,
                'is_active' => true,
            ],

            // Kategori 3: Non-Kopi
            [
                'id' => 7,
                'category_id' => 3,
                'code' => 'MN-07',
                'name' => 'Iced Matcha Latte',
                'description' => 'Bubuk matcha premium Uji dicampur susu segar dingin.',
                'base_price' => 26000,
                'is_active' => true,
            ],
            [
                'id' => 8,
                'category_id' => 3,
                'code' => 'MN-08',
                'name' => 'Dark Chocolate Iced',
                'description' => 'Cokelat hitam pekat disajikan dingin dengan susu creamy.',
                'base_price' => 24000,
                'is_active' => true,
            ],
            [
                'id' => 9,
                'category_id' => 3,
                'code' => 'MN-09',
                'name' => 'Lychee Iced Tea',
                'description' => 'Teh hitam seduh dingin dengan sirup dan buah leci utuh.',
                'base_price' => 20000,
                'is_active' => true,
            ],

            // Kategori 4: Roti & Camilan
            [
                'id' => 10,
                'category_id' => 4,
                'code' => 'MN-10',
                'name' => 'Butter Croissant',
                'description' => 'Pastry renyah berlapis dengan mentega Prancis panggang hangat.',
                'base_price' => 22000,
                'is_active' => true,
            ],
            [
                'id' => 11,
                'category_id' => 4,
                'code' => 'MN-11',
                'name' => 'Chocolate Danish',
                'description' => 'Pastry manis berlapis isi dark chocolate stick.',
                'base_price' => 24000,
                'is_active' => true,
            ],
            [
                'id' => 12,
                'category_id' => 4,
                'code' => 'MN-12',
                'name' => 'Smoked Beef & Cheese Sandwich',
                'description' => 'Roti panggang isi daging asap, keju cheddar, dan saus mayo.',
                'base_price' => 28000,
                'is_active' => true,
            ],
        ];

        foreach ($menus as $menu) {
            Menu::updateOrCreate(
                ['code' => $menu['code']],
                $menu
            );
        }
    }
}