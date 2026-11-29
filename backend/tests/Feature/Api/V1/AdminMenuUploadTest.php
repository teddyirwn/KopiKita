<?php

namespace Tests\Feature\Api\V1;

use App\Models\Category;
use App\Models\Menu;
use App\Models\Outlet;
use App\Models\OutletMenu;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AdminMenuUploadTest extends TestCase
{
    use RefreshDatabase;

    private Category $category;

    private User $admin;

    protected function setUp(): void
    {
        parent::setUp();

        $this->category = Category::create([
            'slug' => 'kopi-susu',
            'name' => 'Kopi Susu',
            'icon' => 'coffee',
            'sort_order' => 1,
        ]);

        Outlet::create([
            'code' => 'OUT-TEST1',
            'name' => 'KopiKita Test',
            'location_detail' => 'Jl. Test',
            'open_time' => '07:00:00',
            'close_time' => '17:00:00',
            'is_active' => true,
        ]);

        $this->admin = User::create([
            'name' => 'Admin Test',
            'email' => 'admin@kopikita.test',
            'phone_number' => '081200001111',
            'password' => bcrypt('password'),
            'role' => 'admin',
        ]);
    }

    private function payload(array $overrides = []): array
    {
        return array_merge([
            'code' => 'MN-TEST01',
            'name' => 'Es Kopi Susu Test',
            'category_id' => $this->category->id,
            'base_price' => 20000,
            'description' => 'Deskripsi menu test.',
        ], $overrides);
    }

    public function test_admin_buat_menu_dengan_upload_file(): void
    {
        Storage::fake('public');
        Sanctum::actingAs($this->admin);

        $response = $this->post('/api/v1/admin/menus', $this->payload([
            'image' => UploadedFile::fake()->image('kopi.jpg', 400, 300)->size(500),
        ]))->assertStatus(201);

        $imageUrl = $response->json('data.image_url');
        $this->assertIsString($imageUrl);
        $this->assertStringContainsString('/storage/menus/', $imageUrl);

        Storage::disk('public')->assertExists('menus/'.basename(parse_url($imageUrl, PHP_URL_PATH)));

        // outlet_menus terinisialisasi untuk semua outlet aktif
        $this->assertSame(1, OutletMenu::where('menu_id', $response->json('data.id'))->count());
    }

    public function test_admin_buat_menu_tanpa_file_image_url_null(): void
    {
        Sanctum::actingAs($this->admin);

        $this->post('/api/v1/admin/menus', $this->payload())
            ->assertStatus(201)
            ->assertJsonPath('data.image_url', null);

        // image_url tidak lagi diterima sebagai input
        $this->post('/api/v1/admin/menus', $this->payload([
            'code' => 'MN-TEST09',
            'image_url' => 'https://placehold.co/400x300?text=Kopi',
        ]))->assertStatus(201)
            ->assertJsonPath('data.image_url', null);
    }

    public function test_upload_gambar_invalid_ditolak(): void
    {
        Storage::fake('public');
        Sanctum::actingAs($this->admin);

        // Bukan gambar
        $this->post('/api/v1/admin/menus', $this->payload([
            'image' => UploadedFile::fake()->create('dokumen.txt', 10),
        ]))->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR')
            ->assertJsonPath('error.details.image.0', 'File harus berupa gambar.');

        // Lebih dari 2 MB
        $this->post('/api/v1/admin/menus', $this->payload([
            'image' => UploadedFile::fake()->image('besar.jpg')->size(3072),
        ]))->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR');

        // Format tidak didukung
        $this->post('/api/v1/admin/menus', $this->payload([
            'image' => UploadedFile::fake()->create('animasi.gif', 100),
        ]))->assertStatus(422);
    }

    public function test_update_menu_dengan_file_baru_menghapus_file_lama(): void
    {
        Storage::fake('public');
        Sanctum::actingAs($this->admin);

        $create = $this->post('/api/v1/admin/menus', $this->payload([
            'image' => UploadedFile::fake()->image('awal.jpg', 400, 300)->size(100),
        ]))->assertStatus(201);

        $menuId = $create->json('data.id');
        $oldPath = 'menus/'.basename(parse_url($create->json('data.image_url'), PHP_URL_PATH));
        Storage::disk('public')->assertExists($oldPath);

        // Update dengan file baru: field lain opsional (sometimes)
        $this->put("/api/v1/admin/menus/{$menuId}", [
            'name' => 'Nama Baru',
            'image' => UploadedFile::fake()->image('baru.png', 300, 300)->size(200),
        ])->assertStatus(200);

        $menu = Menu::find($menuId);
        $this->assertSame('Nama Baru', $menu->name);
        $this->assertStringContainsString('/storage/menus/', (string) $menu->image_url);

        Storage::disk('public')->assertMissing($oldPath);
        Storage::disk('public')->assertExists('menus/'.basename(parse_url((string) $menu->image_url, PHP_URL_PATH)));
    }

    public function test_update_menu_tanpa_file_membiarkan_image_url(): void
    {
        Storage::fake('public');
        Sanctum::actingAs($this->admin);

        $create = $this->post('/api/v1/admin/menus', $this->payload([
            'image' => UploadedFile::fake()->image('awal.jpg', 400, 300)->size(100),
        ]))->assertStatus(201);

        $imageUrl = $create->json('data.image_url');

        $this->put("/api/v1/admin/menus/{$create->json('data.id')}", [
            'name' => 'Menu Baru',
        ])->assertStatus(200)
            ->assertJsonPath('data.image_url', $imageUrl);
    }
}
