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
            'code' => 'MN-01',
            'name' => 'Kopi Susu Gula Aren',
            'base_price' => 22000,
            'is_active' => true,
        ]);

        $this->menu2 = Menu::create([
            'category_id' => $this->category->id,
            'code' => 'MN-02',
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
          ->assertJsonPath('error.code', 'ORDER_CANNOT_BE_CANCELLED');

        // Barista membatalkan saat DIPROSES dengan alasan wajib -> diizinkan
        Sanctum::actingAs($this->barista1);
        $this->patchJson("/api/v1/admin/outlets/{$this->outlet1->id}/orders/{$orderId}/status", [
            'status' => Order::STATUS_DIBATALKAN,
            'cancel_reason' => 'Mesin espresso sedang maintenance',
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
}