<?php

namespace Database\Seeders;

use App\Models\Menu;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Storage;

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
                'image' => 'mn-01.jpg',
                'description' => 'Espresso house blend, susu segar, dan gula aren organik.',
                'base_price' => 22000,
                'is_active' => true,
            ],
            [
                'category_id' => 1,
                'name' => 'Kopi Susu Pandan',
                'image' => 'mn-02.jpg',
                'description' => 'Kopi susu creamy dengan sirup ekstrak pandan alami.',
                'base_price' => 24000,
                'is_active' => true,
            ],
            [
                'category_id' => 1,
                'name' => 'Kopi Susu Hazelnut',
                'image' => 'mn-03.jpg',
                'description' => 'Perpaduan espresso, susu full cream, dan aroma hazelnut panggang.',
                'base_price' => 25000,
                'is_active' => true,
            ],

            // Kategori 2: Kopi Klasik
            [
                'category_id' => 2,
                'name' => 'Iced Americano',
                'image' => 'mn-04.jpg',
                'description' => 'Double shot espresso dengan air dingin yang menyegarkan.',
                'base_price' => 18000,
                'is_active' => true,
            ],
            [
                'category_id' => 2,
                'name' => 'Hot Cappuccino',
                'image' => 'mn-05.jpg',
                'description' => 'Espresso seimbang dengan steamed milk dan microfoam lembut.',
                'base_price' => 23000,
                'is_active' => true,
            ],
            [
                'category_id' => 2,
                'name' => 'Iced Cafe Latte',
                'image' => 'mn-06.jpg',
                'description' => 'Double shot espresso dengan susu segar dingin tanpa pemanis.',
                'base_price' => 24000,
                'is_active' => true,
            ],

            // Kategori 3: Non-Kopi
            [
                'category_id' => 3,
                'name' => 'Iced Matcha Latte',
                'image' => 'mn-07.jpg',
                'description' => 'Bubuk matcha premium Uji dicampur susu segar dingin.',
                'base_price' => 26000,
                'is_active' => true,
            ],
            [
                'category_id' => 3,
                'name' => 'Dark Chocolate Iced',
                'image' => 'mn-08.jpg',
                'description' => 'Cokelat hitam pekat disajikan dingin dengan susu creamy.',
                'base_price' => 24000,
                'is_active' => true,
            ],
            [
                'category_id' => 3,
                'name' => 'Lychee Iced Tea',
                'image' => 'mn-09.jpg',
                'description' => 'Teh hitam seduh dingin dengan sirup dan buah leci utuh.',
                'base_price' => 20000,
                'is_active' => true,
            ],

            // Kategori 4: Roti & Camilan
            [
                'category_id' => 4,
                'name' => 'Butter Croissant',
                'image' => 'mn-10.jpg',
                'description' => 'Pastry renyah berlapis dengan mentega Prancis panggang hangat.',
                'base_price' => 22000,
                'is_active' => true,
            ],
            [
                'category_id' => 4,
                'name' => 'Chocolate Danish',
                'image' => 'mn-11.jpg',
                'description' => 'Pastry manis berlapis isi dark chocolate stick.',
                'base_price' => 24000,
                'is_active' => true,
            ],
            [
                'category_id' => 4,
                'name' => 'Smoked Beef & Cheese Sandwich',
                'image' => 'mn-12.jpg',
                'description' => 'Roti panggang isi daging asap, keju cheddar, dan saus mayo.',
                'base_price' => 28000,
                'is_active' => true,
            ],
        ];

        foreach ($menus as $menu) {
            // Kode unik format MN- + 6 karakter acak bebas-ambigu (BR: kode menu unik).
            $menu['code'] = $this->generateUniqueCode();

            // Gambar menu hanya via file lokal (seeded-image), tanpa URL eksternal.
            $imageFile = $menu['image'];
            unset($menu['image']);
            $menu['image_url'] = $this->seedImage($imageFile, $menu['name']);

            // (kode acak berubah tiap run sehingga tidak boleh dipakai sebagai key).
            Menu::updateOrCreate(['name' => $menu['name']], $menu);
        }
    }

    /**
     * Tulis gambar placeholder lokal (mn-01.jpg dst) ke disk public dan
     * kembalikan URL absolutnya; file di-reuse antar-run agar idempoten.
     */
    private function seedImage(string $fileName, string $menuName): string
    {
        $path = 'menus/'.$fileName;

        if (! Storage::disk('public')->exists($path)) {
            $image = imagecreatetruecolor(400, 300);
            $bg = imagecolorallocate($image, 43, 33, 24);    // cokelat tua
            $fg = imagecolorallocate($image, 255, 244, 231); // krem
            imagefilledrectangle($image, 0, 0, 399, 299, $bg);

            $text = mb_strtoupper($menuName);
            $words = explode(' ', $text);
            $lines = [];
            $current = '';
            foreach ($words as $word) {
                $candidate = trim($current.' '.$word);
                if (strlen($candidate) > 18) {
                    if ($current !== '') {
                        $lines[] = $current;
                    }
                    $current = $word;
                } else {
                    $current = $candidate;
                }
            }
            if ($current !== '') {
                $lines[] = $current;
            }
            $lines = array_slice($lines, 0, 3);

            $y = 150 - (count($lines) * 12);
            foreach ($lines as $line) {
                imagestring($image, 5, 20, $y, $line, $fg);
                $y += 24;
            }

            ob_start();
            imagejpeg($image, null, 85);
            $contents = ob_get_clean();
            imagedestroy($image);

            Storage::disk('public')->put($path, $contents);
        }

        return url('storage/'.$path);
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
