<?php

namespace Tests\Feature\Api\V1;

use App\Models\Category;
use App\Models\Menu;
use App\Models\Order;
use App\Models\Outlet;
use App\Models\OutletMenu;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AdminOutletCategoryCrudTest extends TestCase
{
    use RefreshDatabase;

    private Outlet $outlet;
    private Category $category;
    private Menu $menu;
    private User $customer;
    private User $barista;
    private User $admin;

    protected function setUp(): void
    {
        parent::setUp();

        Carbon::setTestNow(Carbon::parse('2026-11-26 10:00:00', 'Asia/Jakarta'));

        $this->outlet = Outlet::create([
            'code' => 'OUT-01',
            'name' => 'KopiKita Sudirman',
            'location_detail' => 'Jl. Sudirman',
            'open_time' => '07:00:00',
            'close_time' => '17:00:00',
            'is_active' => true,
        ]);

        $this->category = Category::create([
            'slug' => 'kopi',
            'name' => 'Kopi',
            'icon' => 'coffee',
            'sort_order' => 1,
        ]);

        $this->menu = Menu::create([
            'category_id' => $this->category->id,
            'code' => 'MN-TEST01',
            'name' => 'Kopi Susu Gula Aren',
            'base_price' => 22000,
            'is_active' => true,
        ]);

        OutletMenu::create([
            'outlet_id' => $this->outlet->id,
            'menu_id' => $this->menu->id,
            'is_available' => true,
        ]);

        $this->customer = User::create([
            'name' => 'Pelanggan Test',
            'email' => 'customer@kopikita.test',
            'phone_number' => '081234567890',
            'password' => bcrypt('password'),
            'role' => 'customer',
        ]);

        $this->barista = User::create([
            'name' => 'Barista Test',
            'email' => 'barista@kopikita.test',
            'phone_number' => '081299998888',
            'password' => bcrypt('password'),
            'role' => 'barista',
            'outlet_id' => $this->outlet->id,
        ]);

        $this->admin = User::create([
            'name' => 'Admin Test',
            'email' => 'admin@kopikita.test',
            'phone_number' => '081200001111',
            'password' => bcrypt('password'),
            'role' => 'admin',
        ]);
    }

    public function test_qa15_admin_buat_outlet_baru_dan_outlet_menus_terinisialisasi(): void
    {
        Sanctum::actingAs($this->admin);

        $response = $this->postJson('/api/v1/admin/outlets', [
            'code' => 'OUT-99',
            'name' => 'KopiKita Bandung',
            'location_detail' => 'Jl. Dago',
            'open_time' => '08:00',
            'close_time' => '20:00',
        ])->assertStatus(201);

        $outletId = $response->json('data.id');

        // Jam dinormalisasi ke HH:mm:ss
        $response->assertJsonPath('data.open_time', '08:00:00')
            ->assertJsonPath('data.close_time', '20:00:00');

        // Pivot dibuat untuk semua menu yang belum dihapus
        $this->assertDatabaseHas('outlet_menus', [
            'outlet_id' => $outletId,
            'menu_id' => $this->menu->id,
            'is_available' => true,
        ]);
    }

    public function test_qa16_admin_hapus_outlet_ditolak_bila_pesanan_atau_staf_aktif(): void
    {
        Sanctum::actingAs($this->admin);

        // Ada staf aktif di outlet -> tolak
        $this->deleteJson("/api/v1/admin/outlets/{$this->outlet->id}")
            ->assertStatus(422)
            ->assertJsonPath('error.code', 'OUTLET_IN_USE')
            ->assertJsonPath('error.details.active_staff', 1);

        // Kosongkan staf
        $this->barista->update(['is_active' => false]);

        // Tambah pesanan aktif -> tetap tolak dengan active_orders
        Sanctum::actingAs($this->customer);
        $this->postJson('/api/v1/orders', [
            'outlet_id' => $this->outlet->id,
            'items' => [['menu_id' => $this->menu->id, 'quantity' => 1]],
        ])->assertStatus(201);

        Sanctum::actingAs($this->admin);
        $this->deleteJson("/api/v1/admin/outlets/{$this->outlet->id}")
            ->assertStatus(422)
            ->assertJsonPath('error.code', 'OUTLET_IN_USE')
            ->assertJsonPath('error.details.active_orders', 1);

        // Kosongkan pesanan aktif
        Order::query()->update(['status' => Order::STATUS_SELESAI]);

        // Baru bisa dihapus (soft delete -> deleted_at terisi)
        $this->deleteJson("/api/v1/admin/outlets/{$this->outlet->id}")
            ->assertStatus(200)
            ->assertJsonPath('data', null);

        $this->assertSoftDeleted('outlets', ['id' => $this->outlet->id]);
    }

    public function test_qa17_barista_dan_customer_ditolak_akses_crud_outlet_dan_kategori(): void
    {
        Sanctum::actingAs($this->barista);
        $this->getJson('/api/v1/admin/outlets')->assertStatus(403)
            ->assertJsonPath('error.code', 'FORBIDDEN');
        $this->postJson('/api/v1/admin/categories', ['name' => 'X'])->assertStatus(403);

        Sanctum::actingAs($this->customer);
        $this->postJson('/api/v1/admin/outlets', ['code' => 'OUT-X', 'name' => 'X', 'location_detail' => 'X', 'open_time' => '08:00', 'close_time' => '17:00'])->assertStatus(403);
    }

    public function test_qa20_admin_hapus_kategori_ditolak_saat_punya_menu_aktif(): void
    {
        Sanctum::actingAs($this->admin);

        // Kategori masih dipakai menu aktif -> tolak + menu_count
        $this->deleteJson("/api/v1/admin/categories/{$this->category->id}")
            ->assertStatus(422)
            ->assertJsonPath('error.code', 'CATEGORY_IN_USE')
            ->assertJsonPath('error.details.menu_count', 1);

        // Hapus menu -> kategori bisa dihapus (soft) & hilang dari GET /categories
        $this->menu->delete();

        $this->deleteJson("/api/v1/admin/categories/{$this->category->id}")
            ->assertStatus(200)
            ->assertJsonPath('data', null);

        $this->assertSoftDeleted('categories', ['id' => $this->category->id]);

        $this->getJson('/api/v1/categories')
            ->assertStatus(200)
            ->assertJsonMissing(['id' => $this->category->id]);
    }

    public function test_code_outlet_unik_termasuk_yang_sudah_dihapus(): void
    {
        Sanctum::actingAs($this->admin);

        $this->outlet->delete();

        $this->postJson('/api/v1/admin/outlets', [
            'code' => 'OUT-01',
            'name' => 'Duplikat',
            'location_detail' => 'Jl. Test',
            'open_time' => '08:00',
            'close_time' => '17:00',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR');
    }

    public function test_close_time_harus_setelah_open_time_dan_kategori_slug_otomatis(): void
    {
        Sanctum::actingAs($this->admin);

        $this->postJson('/api/v1/admin/outlets', [
            'code' => 'OUT-50',
            'name' => 'Salah Jam',
            'location_detail' => 'Jl. Test',
            'open_time' => '10:00',
            'close_time' => '08:00',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR');

        $response = $this->postJson('/api/v1/admin/categories', [
            'name' => 'Snack Ringan',
        ])->assertStatus(201);

        $response->assertJsonPath('data.slug', 'snack-ringan');
    }

    public function test_daftar_outlet_admin_berpaginasi_dan_filter(): void
    {
        Sanctum::actingAs($this->admin);

        $response = $this->getJson('/api/v1/admin/outlets?per_page=1')
            ->assertStatus(200);

        $this->assertSame(1, $response->json('meta.pagination.per_page'));
        $this->assertSame(1, $response->json('meta.pagination.total'));
        $this->assertSame(1, $response->json('meta.pagination.current_page'));

        // is_open_now ada di resource admin
        $this->assertArrayHasKey('is_open_now', $response->json('data.0'));
    }
}