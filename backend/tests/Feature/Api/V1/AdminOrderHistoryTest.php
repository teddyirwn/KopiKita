<?php

namespace Tests\Feature\Api\V1;

use App\Models\Order;
use App\Models\OrderStatusLog;
use App\Models\Outlet;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AdminOrderHistoryTest extends TestCase
{
    use RefreshDatabase;

    private function makeOutlet(string $code, string $name): Outlet
    {
        return Outlet::create([
            'code' => $code,
            'name' => $name,
            'location_detail' => 'Jl. Test',
            'open_time' => '07:00:00',
            'close_time' => '17:00:00',
            'is_active' => true,
        ]);
    }

    private function makeUser(string $role, ?Outlet $outlet = null): User
    {
        return User::create([
            'name' => $role === 'admin' ? 'Admin Test' : 'Barista Test',
            'email' => $role.($outlet?->id ?? '').'@kopikita.test',
            'phone_number' => '0812'.str_pad((string) random_int(10000000, 99999999), 8, '0'),
            'password' => bcrypt('password'),
            'role' => $role,
            'outlet_id' => $outlet?->id,
        ]);
    }

    private function makeCustomer(string $name, string $phone): User
    {
        return User::create([
            'name' => $name,
            'email' => strtolower(str_replace(' ', '', $name)).'@kopikita.test',
            'phone_number' => $phone,
            'password' => bcrypt('password'),
            'role' => 'customer',
        ]);
    }

    private function makeOrder(Outlet $outlet, User $customer, string $status, string $code, string $date): Order
    {
        return Order::create([
            'outlet_id' => $outlet->id,
            'customer_id' => $customer->id,
            'pickup_code' => $code,
            'pickup_date' => $date,
            'status' => $status,
            'total_amount' => 22000,
        ]);
    }

    public function test_qa21_barista_hanya_outlet_own_admin_semua(): void
    {
        Carbon::setTestNow(Carbon::parse('2026-11-27 10:00:00', 'Asia/Jakarta'));

        $outlet1 = $this->makeOutlet('OUT-01', 'KopiKita Sudirman');
        $outlet2 = $this->makeOutlet('OUT-02', 'KopiKita Kuningan');
        $admin = $this->makeUser('admin');
        $barista = $this->makeUser('barista', $outlet1);
        $customer = $this->makeCustomer('Rina Test', '081234567890');

        $this->makeOrder($outlet1, $customer, Order::STATUS_SELESAI, 'AAAAAA', '2026-11-27');
        $this->makeOrder($outlet2, $customer, Order::STATUS_DIBATALKAN, 'BBBBBB', '2026-11-27');

        // Barista tanpa filter -> hanya OUT-01
        Sanctum::actingAs($barista);
        $this->getJson('/api/v1/admin/orders/history')
            ->assertStatus(200)
            ->assertJsonPath('meta.pagination.total', 1)
            ->assertJsonPath('data.0.pickup_code', 'AAAAAA');

        // Barista minta outlet_id lain -> 403 OUTLET_MISMATCH
        $this->getJson('/api/v1/admin/orders/history?outlet_id='.$outlet2->id)
            ->assertStatus(403)
            ->assertJsonPath('error.code', 'OUTLET_MISMATCH');

        // Admin tanpa filter -> semua outlet
        Sanctum::actingAs($admin);
        $this->getJson('/api/v1/admin/orders/history')
            ->assertStatus(200)
            ->assertJsonPath('meta.pagination.total', 2);

        // Admin filter outlet_id -> hanya outlet tsb
        $this->getJson('/api/v1/admin/orders/history?outlet_id='.$outlet1->id)
            ->assertStatus(200)
            ->assertJsonPath('meta.pagination.total', 1)
            ->assertJsonPath('data.0.pickup_code', 'AAAAAA');
    }

    public function test_history_filter_status_search_dan_urutan_terbaru(): void
    {
        Carbon::setTestNow(Carbon::parse('2026-11-27 10:00:00', 'Asia/Jakarta'));

        $outlet = $this->makeOutlet('OUT-01', 'KopiKita Sudirman');
        $admin = $this->makeUser('admin');
        $customer = $this->makeCustomer('Rina Test', '081234567890');

        $orderA = $this->makeOrder($outlet, $customer, Order::STATUS_SELESAI, 'AAAAAA', '2026-11-27');
        $orderA->update(['created_at' => '2026-11-27 09:00:00']);
        $this->makeOrder($outlet, $customer, Order::STATUS_DIBATALKAN, 'BBBBBB', '2026-11-26');
        $this->makeOrder($outlet, $customer, Order::STATUS_MENUNGGU, 'CCCCCC', '2026-11-27');

        Sanctum::actingAs($admin);

        // Default status hanya SELESAI,DIBATALKAN -> 2 (MENUNGGU tidak ikut)
        $this->getJson('/api/v1/admin/orders/history')
            ->assertStatus(200)
            ->assertJsonPath('meta.pagination.total', 2);

        // Filter status DIBATALKAN -> 1
        $this->getJson('/api/v1/admin/orders/history?status=DIBATALKAN')
            ->assertStatus(200)
            ->assertJsonPath('meta.pagination.total', 1)
            ->assertJsonPath('data.0.pickup_code', 'BBBBBB');

        // Status tidak dikenal -> 422 VALIDATION_ERROR
        $this->getJson('/api/v1/admin/orders/history?status=HILANG')
            ->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR');

        // Search kode pengambilan persis (case-insensitive)
        $this->getJson('/api/v1/admin/orders/history?search=aaaaaa')
            ->assertStatus(200)
            ->assertJsonPath('meta.pagination.total', 1)
            ->assertJsonPath('data.0.pickup_code', 'AAAAAA');

        // Search nama pelanggan
        $this->getJson('/api/v1/admin/orders/history?search=Rina')
            ->assertStatus(200)
            ->assertJsonPath('meta.pagination.total', 2);

        // Filter date
        $this->getJson('/api/v1/admin/orders/history?date_from=2026-11-27&date_to=2026-11-27')
            ->assertStatus(200)
            ->assertJsonPath('meta.pagination.total', 1)
            ->assertJsonPath('data.0.pickup_code', 'AAAAAA');

        // date_from > date_to -> 422
        $this->getJson('/api/v1/admin/orders/history?date_from=2026-11-27&date_to=2026-11-26')
            ->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR');

        // Urutan created_at terbaru dulu (SELESAI siang, DIBATALKAN kemarin)
        $codes = collect($this->getJson('/api/v1/admin/orders/history')->json('data'))
            ->pluck('pickup_code')
            ->all();
        $this->assertSame(['AAAAAA', 'BBBBBB'], $codes);
    }

    public function test_detail_termasuk_status_logs_dan_barista_outlet_lain_403(): void
    {
        Carbon::setTestNow(Carbon::parse('2026-11-27 10:00:00', 'Asia/Jakarta'));

        $outlet1 = $this->makeOutlet('OUT-01', 'KopiKita Sudirman');
        $outlet2 = $this->makeOutlet('OUT-02', 'KopiKita Kuningan');
        $admin = $this->makeUser('admin');
        $barista1 = $this->makeUser('barista', $outlet1);
        $barista2 = $this->makeUser('barista', $outlet2);
        $customer = $this->makeCustomer('Rina Test', '081234567890');

        $order = $this->makeOrder($outlet1, $customer, Order::STATUS_SELESAI, 'AAAAAA', '2026-11-27');

        OrderStatusLog::create([
            'order_id' => $order->id,
            'from_status' => null,
            'to_status' => Order::STATUS_MENUNGGU,
            'changed_by_user_id' => $customer->id,
            'changed_at' => '2026-11-27 08:00:00',
        ]);
        OrderStatusLog::create([
            'order_id' => $order->id,
            'from_status' => Order::STATUS_MENUNGGU,
            'to_status' => Order::STATUS_SELESAI,
            'changed_by_user_id' => $barista1->id,
            'changed_at' => '2026-11-27 09:00:00',
        ]);

        // Barista outlet sendiri -> 200 + status_logs lengkap
        Sanctum::actingAs($barista1);
        $this->getJson('/api/v1/admin/orders/'.$order->id)
            ->assertStatus(200)
            ->assertJsonPath('data.pickup_code', 'AAAAAA')
            ->assertJsonPath('data.status_logs.0.to_status', 'MENUNGGU')
            ->assertJsonPath('data.status_logs.1.from_status', 'MENUNGGU')
            ->assertJsonPath('data.status_logs.1.to_status', 'SELESAI')
            ->assertJsonPath('data.status_logs.1.changed_by.name', 'Barista Test');

        // Barista outlet lain -> 403 OUTLET_MISMATCH
        Sanctum::actingAs($barista2);
        $this->getJson('/api/v1/admin/orders/'.$order->id)
            ->assertStatus(403)
            ->assertJsonPath('error.code', 'OUTLET_MISMATCH');

        // Admin -> 200
        Sanctum::actingAs($admin);
        $this->getJson('/api/v1/admin/orders/'.$order->id)
            ->assertStatus(200)
            ->assertJsonPath('data.status_logs.1.to_status', 'SELESAI');

        // Pesanan tidak ada -> 404
        $this->getJson('/api/v1/admin/orders/99999')
            ->assertStatus(404)
            ->assertJsonPath('error.code', 'RESOURCE_NOT_FOUND');
    }
}
