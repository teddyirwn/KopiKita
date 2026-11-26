<?php

namespace Database\Seeders;

use App\Models\Menu;
use Illuminate\Database\Seeder;

class MenuSeeder extends Seeder
{
    /** Alfabet kode menu 6 karakter bebas karakter ambigu (0, O, 1, I, L). */
    private const CODE_CHARS = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

    public function run(): void
    {
        $menus = [
            // Kategori 1: Kopi Susu
            [
                'category_id' => 1,
                'name' => 'Es Kopi Susu Gula Aren',
                'image_url' => 'https://placehold.co/400x300?text=Es+Kopi+Susu',
                'description' => 'Espresso house blend, susu segar, dan gula aren organik.',
                'base_price' => 22000,
                'is_active' => true,
            ],
            [
                'category_id' => 1,
                'name' => 'Kopi Susu Pandan',
                'image_url' => 'https://placehold.co/400x300?text=Es+Kopi+Susu',
                'description' => 'Kopi susu creamy dengan sirup ekstrak pandan alami.',
                'base_price' => 24000,
                'is_active' => true,
            ],
            [
                'category_id' => 1,
                'name' => 'Kopi Susu Hazelnut',
                'image_url' => 'https://placehold.co/400x300?text=Es+Kopi+Susu',
                'description' => 'Perpaduan espresso, susu full cream, dan aroma hazelnut panggang.',
                'base_price' => 25000,
                'is_active' => true,
            ],

            // Kategori 2: Kopi Klasik
            [
                'category_id' => 2,
                'name' => 'Iced Americano',
                'image_url' => 'https://placehold.co/400x300?text=Es+Kopi+Susu',
                'description' => 'Double shot espresso dengan air dingin yang menyegarkan.',
                'base_price' => 18000,
                'is_active' => true,
            ],
            [
                'category_id' => 2,
                'name' => 'Hot Cappuccino',
                'image_url' => 'https://placehold.co/400x300?text=Es+Kopi+Susu',
                'description' => 'Espresso seimbang dengan steamed milk dan microfoam lembut.',
                'base_price' => 23000,
                'is_active' => true,
            ],
            [
                'category_id' => 2,
                'name' => 'Iced Cafe Latte',
                'image_url' => 'https://placehold.co/400x300?text=Es+Kopi+Susu',
                'description' => 'Double shot espresso dengan susu segar dingin tanpa pemanis.',
                'base_price' => 24000,
                'is_active' => true,
            ],

            // Kategori 3: Non-Kopi
            [
                'category_id' => 3,
                'name' => 'Iced Matcha Latte',
                'image_url' => 'https://placehold.co/400x300?text=Es+Kopi+Susu',
                'description' => 'Bubuk matcha premium Uji dicampur susu segar dingin.',
                'base_price' => 26000,
                'is_active' => true,
            ],
            [
                'category_id' => 3,
                'name' => 'Dark Chocolate Iced',
                'image_url' => 'https://placehold.co/400x300?text=Es+Kopi+Susu',
                'description' => 'Cokelat hitam pekat disajikan dingin dengan susu creamy.',
                'base_price' => 24000,
                'is_active' => true,
            ],
            [
                'category_id' => 3,
                'name' => 'Lychee Iced Tea',
                'image_url' => 'https://placehold.co/400x300?text=Es+Kopi+Susu',
                'description' => 'Teh hitam seduh dingin dengan sirup dan buah leci utuh.',
                'base_price' => 20000,
                'is_active' => true,
            ],

            // Kategori 4: Roti & Camilan
            [
                'category_id' => 4,
                'name' => 'Butter Croissant',
                'image_url' => 'https://placehold.co/400x300?text=Es+Kopi+Susu',
                'description' => 'Pastry renyah berlapis dengan mentega Prancis panggang hangat.',
                'base_price' => 22000,
                'is_active' => true,
            ],
            [
                'category_id' => 4,
                'name' => 'Chocolate Danish',
                'image_url' => 'https://placehold.co/400x300?text=Es+Kopi+Susu',
                'description' => 'Pastry manis berlapis isi dark chocolate stick.',
                'base_price' => 24000,
                'is_active' => true,
            ],
            [
                'category_id' => 4,
                'name' => 'Smoked Beef & Cheese Sandwich',
                'image_url' => 'https://placehold.co/400x300?text=Es+Kopi+Susu',
                'description' => 'Roti panggang isi daging asap, keju cheddar, dan saus mayo.',
                'base_price' => 28000,
                'is_active' => true,
            ],
        ];

        foreach ($menus as $menu) {
            // Kode unik format MN- + 6 karakter acak bebas-ambigu (BR: kode menu unik).
            $menu['code'] = $this->generateUniqueCode();

            // (kode acak berubah tiap run sehingga tidak boleh dipakai sebagai key).
            Menu::updateOrCreate(['name' => $menu['name']], $menu);
        }
    }

    private function generateUniqueCode(): string
    {
        $max = strlen(self::CODE_CHARS) - 1;

        do {
            $code = 'MN-';
            for ($i = 0; $i < 6; $i++) {
                $code .= self::CODE_CHARS[random_int(0, $max)];
            }
            // withTrashed(): baris soft-deleted tetap menempati unique index.
        } while (Menu::withTrashed()->where('code', $code)->exists());

        return $code;
    }
}
