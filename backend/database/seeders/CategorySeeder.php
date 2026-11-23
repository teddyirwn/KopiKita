<?php

namespace Database\Seeders;

use App\Models\Category;
use Illuminate\Database\Seeder;

class CategorySeeder extends Seeder
{
    public function run(): void
    {
        $categories = [
            [
                'id' => 1,
                'slug' => 'kopi-susu',
                'name' => 'Kopi Susu',
                'icon' => 'coffee',
                'sort_order' => 1,
            ],
            [
                'id' => 2,
                'slug' => 'kopi-klasik',
                'name' => 'Kopi Klasik',
                'icon' => 'coffee-bean',
                'sort_order' => 2,
            ],
            [
                'id' => 3,
                'slug' => 'non-kopi',
                'name' => 'Non-Kopi',
                'icon' => 'cup-soda',
                'sort_order' => 3,
            ],
            [
                'id' => 4,
                'slug' => 'roti-camilan',
                'name' => 'Roti & Camilan',
                'icon' => 'croissant',
                'sort_order' => 4,
            ],
        ];

        foreach ($categories as $category) {
            Category::updateOrCreate(
                ['slug' => $category['slug']],
                $category
            );
        }
    }
}