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

class BusinessRulesTest extends TestCase
{
    use RefreshDatabase;

    private Outlet $outlet1;

    private Outlet $outlet2;

    private Category $category;

    private Menu $menu1;

    private Menu $menu2;

    private User $customer;

    private User $barista1;

    private User $admin;

    protected function setUp(): void
    {
        parent::setUp();

        Carbon::setTestNow(Carbon::parse('2026-11-23 10:00:00', 'Asia/Jakarta'));

        $this->outlet1 = Outlet::create([
            'code' => 'OUT-01',
            'name' => 'KopiKita Sudirman',
            'location_detail' => 'Jl. Sudirman',
            'open_time' => '07:00:00',
            'close_time' => '17:00:00',
            'is_active' => true,
        ]);

        $this->outlet2 = Outlet::create([
            'code' => 'OUT-02',
            'name' => 'KopiKita Ahmad Yani',
            'location_detail' => 'Jl. Ahmad Yani',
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

        $this->menu1 = Menu::create([
            'category_id' => $this->category->id,
            'code' => 'MN-K7P9M2',
            'name' => 'Kopi Susu Gula Aren',
            'base_price' => 22000,
            'is_active' => true,
        ]);

        $this->menu2 = Menu::create([
            'category_id' => $this->category->id,
            'code' => 'MN-7W5VRQ',
            'name' => 'Butter Croissant',
            'base_price' => 25000,
            'is_active' => true,
        ]);

        OutletMenu::create(['outlet_id' => $this->outlet1->id, 'menu_id' => $this->menu1->id, 'is_available' => true]);
        OutletMenu::create(['outlet_id' => $this->outlet1->id, 'menu_id' => $this->menu2->id, 'is_available' => false]);
        OutletMenu::create(['outlet_id' => $this->outlet2->id, 'menu_id' => $this->menu2->id, 'is_available' => true]);

        $this->customer = User::create([
            'name' => 'Pelanggan Test',
            'email' => 'customer@kopikita.test',
            'phone_number' => '081234567890',
            'password' => bcrypt('password'),
            'role' => 'customer',
        ]);

        $this->barista1 = User::create([
            'name' => 'Barista 1',
            'email' => 'barista1@kopikita.test',
            'phone_number' => '081299998888',
            'password' => bcrypt('password'),
            'role' => 'barista',
            'outlet_id' => $this->outlet1->id,
        ]);

        $this->admin = User::create([
            'name' => 'Admin KopiKita',
            'email' => 'admin@kopikita.test',
            'phone_number' => '081200001111',
            'password' => bcrypt('password'),
            'role' => 'admin',
        ]);
    }

    public function test_br01_registrasi_pelanggan_wajib_mengisi_nomor_hp(): void
    {
        $response = $this->postJson('/api/v1/auth/register', [
            'name' => 'Budi',
            'email' => 'budi@kopikita.test',
            'password' => 'password123',
            'password_confirmation' => 'password123',
        ]);

        $response->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR');
    }

    public function test_br02_antrean_barista_fifo_beserta_nomor_hp_dan_transisi_status_berurutan(): void
    {
        Sanctum::actingAs($this->customer);

        $firstOrder = $this->postJson('/api/v1/orders', [
            'outlet_id' => $this->outlet1->id,
            'items' => [['menu_id' => $this->menu1->id, 'quantity' => 1]],
        ])->assertStatus(201)->json('data');

        Carbon::setTestNow(Carbon::parse('2026-11-23 10:05:00', 'Asia/Jakarta'));

        $secondOrder = $this->postJson('/api/v1/orders', [
            'outlet_id' => $this->outlet1->id,
            'items' => [['menu_id' => $this->menu1->id, 'quantity' => 2]],
        ])->assertStatus(201)->json('data');

        // Barista melihat antrean FIFO beserta nomor HP pelanggan
        Sanctum::actingAs($this->barista1);

        $queueRes = $this->getJson("/api/v1/admin/outlets/{$this->outlet1->id}/orders")
            ->assertStatus(200);

        $this->assertEquals($firstOrder['id'], $queueRes->json('data.0.id'));
        $this->assertEquals($secondOrder['id'], $queueRes->json('data.1.id'));
        $this->assertEquals('081234567890', $queueRes->json('data.0.customer.phone_number'));

        // Lompat status MENUNGGU -> SELESAI wajib ditolak (BR-02)
        $this->patchJson("/api/v1/admin/outlets/{$this->outlet1->id}/orders/{$firstOrder['id']}/status", [
            'status' => Order::STATUS_SELESAI,
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'INVALID_STATUS_TRANSITION');

        // Transisi sah berurutan: MENUNGGU -> DIPROSES -> SIAP_DIAMBIL -> SELESAI
        $this->patchJson("/api/v1/admin/outlets/{$this->outlet1->id}/orders/{$firstOrder['id']}/status", [
            'status' => Order::STATUS_DIPROSES,
        ])->assertStatus(200)->assertJsonPath('data.status', Order::STATUS_DIPROSES);

        $this->patchJson("/api/v1/admin/outlets/{$this->outlet1->id}/orders/{$firstOrder['id']}/status", [
            'status' => Order::STATUS_SIAP_DIAMBIL,
        ])->assertStatus(200)->assertJsonPath('data.status', Order::STATUS_SIAP_DIAMBIL);

        $this->patchJson("/api/v1/admin/outlets/{$this->outlet1->id}/orders/{$firstOrder['id']}/status", [
            'status' => Order::STATUS_SELESAI,
        ])->assertStatus(200)->assertJsonPath('data.status', Order::STATUS_SELESAI);
    }

    public function test_br03_aturan_pembatalan_pesanan_oleh_pelanggan_dan_barista(): void
    {
        Sanctum::actingAs($this->customer);

        $orderId = $this->postJson('/api/v1/orders', [
            'outlet_id' => $this->outlet1->id,
            'items' => [['menu_id' => $this->menu1->id, 'quantity' => 1]],
        ])->json('data.id');

        // Barista memproses pesanan -> DIPROSES
        Sanctum::actingAs($this->barista1);
        $this->patchJson("/api/v1/admin/outlets/{$this->outlet1->id}/orders/{$orderId}/status", [
            'status' => Order::STATUS_DIPROSES,
        ])->assertStatus(200);

        // Pelanggan mencoba membatalkan pesanan yang sudah DIPROSES -> wajib ditolak
        Sanctum::actingAs($this->customer);
        $this->postJson("/api/v1/orders/{$orderId}/cancel", [
            'cancel_reason' => 'Ingin membatalkan pesanan',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'ORDER_CANNOT_BE_CANCELLED')
            ->assertJsonPath('error.details.current_status', Order::STATUS_DIPROSES)
            ->assertJsonPath('error.details.allowed_status_for_cancel', Order::STATUS_MENUNGGU);

        // Barista mencoba membatalkan saat DIPROSES -> wajib ditolak (BR-01)
        Sanctum::actingAs($this->barista1);
        $this->patchJson("/api/v1/admin/outlets/{$this->outlet1->id}/orders/{$orderId}/status", [
            'status' => Order::STATUS_DIBATALKAN,
            'cancel_reason' => 'Mesin espresso sedang maintenance',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'ORDER_CANNOT_BE_CANCELLED')
            ->assertJsonPath('error.details.current_status', Order::STATUS_DIPROSES)
            ->assertJsonPath('error.details.allowed_status_for_cancel', Order::STATUS_MENUNGGU);

        // Barista membatalkan pesanan yang masih MENUNGGU -> diizinkan
        Sanctum::actingAs($this->customer);
        $pendingOrderId = $this->postJson('/api/v1/orders', [
            'outlet_id' => $this->outlet1->id,
            'items' => [['menu_id' => $this->menu1->id, 'quantity' => 1]],
        ])->assertStatus(201)->json('data.id');

        Sanctum::actingAs($this->barista1);
        $this->patchJson("/api/v1/admin/outlets/{$this->outlet1->id}/orders/{$pendingOrderId}/status", [
            'status' => Order::STATUS_DIBATALKAN,
            'cancel_reason' => 'Stok susu habis',
        ])->assertStatus(200)->assertJsonPath('data.status', Order::STATUS_DIBATALKAN);
    }

    public function test_br04_pesanan_ditolak_jika_menu_habis_di_outlet_tujuan(): void
    {
        Sanctum::actingAs($this->customer);

        // menu2 habis di outlet1 -> wajib ditolak
        $this->postJson('/api/v1/orders', [
            'outlet_id' => $this->outlet1->id,
            'items' => [['menu_id' => $this->menu2->id, 'quantity' => 1]],
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'MENU_UNAVAILABLE');

        // menu2 tersedia di outlet2 -> wajib berhasil
        $this->postJson('/api/v1/orders', [
            'outlet_id' => $this->outlet2->id,
            'items' => [['menu_id' => $this->menu2->id, 'quantity' => 1]],
        ])->assertStatus(201);
    }

    public function test_br05_snapshot_harga_pesanan_tetap_aman_saat_admin_mengubah_harga_menu(): void
    {
        Sanctum::actingAs($this->customer);

        $orderId = $this->postJson('/api/v1/orders', [
            'outlet_id' => $this->outlet1->id,
            'items' => [['menu_id' => $this->menu1->id, 'quantity' => 2]],
        ])->assertStatus(201)
            ->assertJsonPath('data.total_amount', 44000)
            ->json('data.id');

        // Admin menaikkan harga menu1 dari 22000 menjadi 30000
        Sanctum::actingAs($this->admin);
        $this->putJson("/api/v1/admin/menus/{$this->menu1->id}", [
            'base_price' => 30000,
        ])->assertStatus(200);

        // Pesanan lama milik pelanggan tetap mempertahankan harga 22000 (total 44000)
        Sanctum::actingAs($this->customer);
        $this->getJson("/api/v1/orders/{$orderId}")
            ->assertStatus(200)
            ->assertJsonPath('data.total_amount', 44000)
            ->assertJsonPath('data.items.0.unit_price', 22000);
    }

    public function test_br06_tanggal_pengambilan_pesanan_wajib_hari_yang_sama(): void
    {
        Sanctum::actingAs($this->customer);

        $this->postJson('/api/v1/orders', [
            'outlet_id' => $this->outlet1->id,
            'pickup_date' => '2026-11-24',
            'items' => [['menu_id' => $this->menu1->id, 'quantity' => 1]],
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'PICKUP_DATE_INVALID');
    }

    public function test_br07_pesanan_ditolak_jika_outlet_sedang_tutup(): void
    {
        Carbon::setTestNow(Carbon::parse('2026-11-23 19:00:00', 'Asia/Jakarta'));

        Sanctum::actingAs($this->customer);

        $this->postJson('/api/v1/orders', [
            'outlet_id' => $this->outlet1->id,
            'items' => [['menu_id' => $this->menu1->id, 'quantity' => 1]],
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'OUTLET_CLOSED');
    }

    public function test_katalog_outlet_hanya_berisi_menu_milik_outlet_tersebut(): void
    {
        // outlet2 hanya ter-link dengan menu2 -> katalog tidak boleh ikut menampilkan menu1
        $response = $this->getJson("/api/v1/outlets/{$this->outlet2->id}/menus")
            ->assertStatus(200);

        $codes = collect($response->json('data.menus'))->pluck('code')->all();
        $this->assertEquals(['MN-7W5VRQ'], $codes);

        // outlet1 ter-link dengan menu1 (tersedia) dan menu2 (habis) -> keduanya tampil, menu2 ditandai habis
        $response = $this->getJson("/api/v1/outlets/{$this->outlet1->id}/menus")
            ->assertStatus(200);

        $codes = collect($response->json('data.menus'))->pluck('code')->all();
        $this->assertEqualsCanonicalizing(['MN-K7P9M2', 'MN-7W5VRQ'], $codes);

        $menu2 = collect($response->json('data.menus'))->firstWhere('code', 'MN-7W5VRQ');
        $this->assertFalse($menu2['is_available']);
    }

    public function test_toggle_stok_menu_yang_tidak_terdaftar_ditolak_dan_update_mencatat_updated_by(): void
    {
        Sanctum::actingAs($this->admin);

        // menu1 tidak ter-link ke outlet2 -> toggle wajib 404, tidak membuat baris pivot
        $this->patchJson("/api/v1/admin/outlets/{$this->outlet2->id}/menus/{$this->menu1->id}/availability", [
            'is_available' => true,
        ])->assertStatus(404)
            ->assertJsonPath('error.code', 'RESOURCE_NOT_FOUND');

        $this->assertDatabaseMissing('outlet_menus', [
            'outlet_id' => $this->outlet2->id,
            'menu_id' => $this->menu1->id,
        ]);

        // menu2 ter-link ke outlet1 dengan is_available=false -> toggle ke true, updated_by tercatat
        $this->patchJson("/api/v1/admin/outlets/{$this->outlet1->id}/menus/{$this->menu2->id}/availability", [
            'is_available' => true,
        ])->assertStatus(200)
            ->assertJsonPath('data.is_available', true);

        $this->assertDatabaseHas('outlet_menus', [
            'outlet_id' => $this->outlet1->id,
            'menu_id' => $this->menu2->id,
            'is_available' => true,
            'updated_by' => $this->admin->id,
        ]);
    }

    public function test_code_menu_soft_deleted_tidak_bisa_dipakai_ulang_tanpa_error_500(): void
    {
        Sanctum::actingAs($this->admin);

        // Soft delete menu2
        $this->deleteJson("/api/v1/admin/menus/{$this->menu2->id}")->assertStatus(200);

        // Membuat menu baru memakai code milik menu soft-deleted -> ditolak validasi (422 bersih),
        // bukan crash 500 dari unique constraint database.
        $this->postJson('/api/v1/admin/menus', [
            'category_id' => $this->category->id,
            'code' => 'MN-7W5VRQ',
            'name' => 'Espresso Baru',
            'base_price' => 20000,
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR');
    }

    public function test_br03_item_duplikat_diagregasi_dan_total_lebih_5_ditolak(): void
    {
        Sanctum::actingAs($this->customer);

        // Duplikat menu_id (2 + 3) diagregasi menjadi satu baris -> total 5 -> berhasil
        $response = $this->postJson('/api/v1/orders', [
            'outlet_id' => $this->outlet1->id,
            'items' => [
                ['menu_id' => $this->menu1->id, 'quantity' => 2],
                ['menu_id' => $this->menu1->id, 'quantity' => 3],
            ],
        ])->assertStatus(201);

        $this->assertCount(1, $response->json('data.items'));
        $this->assertEquals(5, $response->json('data.items.0.quantity'));
        $this->assertEquals(110000, $response->json('data.total_amount'));

        // Total agregat 6 (3 + 3) melewati batas BR-03 -> MAX_QUANTITY_EXCEEDED
        $this->postJson('/api/v1/orders', [
            'outlet_id' => $this->outlet1->id,
            'items' => [
                ['menu_id' => $this->menu1->id, 'quantity' => 3],
                ['menu_id' => $this->menu1->id, 'quantity' => 3],
            ],
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'MAX_QUANTITY_EXCEEDED')
            ->assertJsonPath('error.details.violations.0.requested_quantity', 6)
            ->assertJsonPath('error.details.violations.0.max_allowed', 5);

        // Satu baris kuantitas 6 langsung -> tetap MAX_QUANTITY_EXCEEDED
        $this->postJson('/api/v1/orders', [
            'outlet_id' => $this->outlet1->id,
            'items' => [['menu_id' => $this->menu1->id, 'quantity' => 6]],
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'MAX_QUANTITY_EXCEEDED');
    }

    public function test_br06_pickup_code_6_karakter_bebas_karakter_ambigu(): void
    {
        Sanctum::actingAs($this->customer);

        // Alfabet kontrak: ABCDEFGHJKMNPQRSTUVWXYZ23456789 -> regex [A-HJ-NP-Z2-9]{6}
        $first = $this->postJson('/api/v1/orders', [
            'outlet_id' => $this->outlet1->id,
            'items' => [['menu_id' => $this->menu1->id, 'quantity' => 1]],
        ])->assertStatus(201)->json('data');

        $second = $this->postJson('/api/v1/orders', [
            'outlet_id' => $this->outlet1->id,
            'items' => [['menu_id' => $this->menu1->id, 'quantity' => 1]],
        ])->assertStatus(201)->json('data');

        $this->assertMatchesRegularExpression('/^[A-HJ-NP-Z2-9]{6}$/', $first['pickup_code']);
        $this->assertMatchesRegularExpression('/^[A-HJ-NP-Z2-9]{6}$/', $second['pickup_code']);
        $this->assertNotSame($first['pickup_code'], $second['pickup_code']);
    }

    public function test_limit_3_pesanan_aktif_per_pelanggan(): void
    {
        Sanctum::actingAs($this->customer);

        for ($i = 0; $i < 3; $i++) {
            $this->postJson('/api/v1/orders', [
                'outlet_id' => $this->outlet1->id,
                'items' => [['menu_id' => $this->menu1->id, 'quantity' => 1]],
            ])->assertStatus(201);
        }

        $this->postJson('/api/v1/orders', [
            'outlet_id' => $this->outlet1->id,
            'items' => [['menu_id' => $this->menu1->id, 'quantity' => 1]],
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'ACTIVE_ORDER_LIMIT_REACHED');
    }
}
