<?php

namespace Tests\Feature\Api\V1;

use App\Jobs\SendOrderStatusPush;
use App\Models\Category;
use App\Models\Menu;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Outlet;
use App\Models\User;
use App\Models\UserDeviceToken;
use App\Services\Fcm\FcmClient;
use App\Services\Fcm\FcmTransientException;
use Illuminate\Foundation\Testing\DatabaseMigrations;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Queue;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class OrderPushNotificationTest extends TestCase
{
    use DatabaseMigrations;

    private Outlet $outlet;

    private User $barista;

    private User $customer;

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'services.fcm.enabled' => true,
            'services.fcm.project_id' => 'test-project',
            'services.fcm.base_url' => 'https://fcm.test',
        ]);

        Cache::put('fcm:access_token:test-project', 'test-access-token', now()->addMinutes(50));

        $this->outlet = Outlet::create([
            'code' => 'OUT-01',
            'name' => 'KopiKita Sudirman Plaza',
            'location_detail' => 'Jl. Sudirman',
            'open_time' => '07:00:00',
            'close_time' => '17:00:00',
            'is_active' => true,
        ]);

        $this->barista = User::create([
            'name' => 'Barista Test',
            'email' => 'barista@kopikita.test',
            'phone_number' => '081299998888',
            'password' => bcrypt('password'),
            'role' => 'barista',
            'outlet_id' => $this->outlet->id,
        ]);

        $this->customer = User::create([
            'name' => 'Pelanggan Test',
            'email' => 'customer@kopikita.test',
            'phone_number' => '081234567890',
            'password' => bcrypt('password'),
            'role' => 'customer',
        ]);
    }

    private static int $orderSequence = 0;

    private function makeOrder(string $status, ?string $cancelReason = null): Order
    {
        $category = Category::firstOrCreate(
            ['slug' => 'kopi-susu'],
            ['name' => 'Kopi Susu', 'icon' => 'coffee', 'sort_order' => 1]
        );

        $menu = Menu::firstOrCreate(
            ['code' => 'MN-TEST01'],
            [
                'category_id' => $category->id,
                'name' => 'Es Kopi Susu Gula Aren',
                'base_price' => 22000,
                'is_active' => true,
            ]
        );

        $order = Order::create([
            'outlet_id' => $this->outlet->id,
            'customer_id' => $this->customer->id,
            'pickup_code' => 'AAAAAA',
            'pickup_date' => now('Asia/Jakarta')->addDays(self::$orderSequence++)->toDateString(),
            'status' => $status,
            'total_amount' => 44000,
            'cancel_reason' => $cancelReason,
        ]);

        OrderItem::create([
            'order_id' => $order->id,
            'menu_id' => $menu->id,
            'menu_name_snapshot' => 'Es Kopi Susu Gula Aren',
            'unit_price_snapshot' => 22000,
            'quantity' => 2,
            'subtotal' => 44000,
        ]);

        return $order;
    }

    private function addToken(string $token = 'fcm_device_token_123456'): UserDeviceToken
    {
        return UserDeviceToken::create([
            'user_id' => $this->customer->id,
            'token' => $token,
            'platform' => 'android',
            'last_used_at' => now(),
        ]);
    }

    private function fakeFcmSuccess(): void
    {
        Http::fake([
            'https://fcm.test/*' => Http::response(['name' => 'projects/test-project/messages/1'], 200),
        ]);
    }

    public function test_qa29_siap_diambil_mengirim_satu_push_per_token_dengan_payload_snapshot(): void
    {
        $this->fakeFcmSuccess();
        $order = $this->makeOrder(Order::STATUS_DIPROSES);
        $this->addToken();

        Sanctum::actingAs($this->barista);

        $this->patchJson("/api/v1/admin/outlets/{$this->outlet->id}/orders/{$order->id}/status", [
            'status' => Order::STATUS_SIAP_DIAMBIL,
        ])->assertStatus(200);

        Http::assertSentCount(1);
        Http::assertSent(function (Request $request) use ($order) {
            $message = $request->data()['message'];

            return $request->url() === 'https://fcm.test/v1/projects/test-project/messages:send'
                && $request->hasHeader('Authorization', 'Bearer test-access-token')
                && $message['token'] === 'fcm_device_token_123456'
                && $message['notification']['title'] === 'Pesanan AAAAAA Siap Diambil!'
                && $message['notification']['body'] === 'KopiKita Sudirman Plaza · 2× Es Kopi Susu Gula Aren · Total Rp 44.000 (bayar di kasir)'
                && $message['data'] === [
                    'type' => 'ORDER_READY',
                    'order_id' => (string) $order->id,
                    'pickup_code' => 'AAAAAA',
                    'status' => 'SIAP_DIAMBIL',
                    'outlet_name' => 'KopiKita Sudirman Plaza',
                ]
                && $message['android'] === [
                    'priority' => 'HIGH',
                    'notification' => ['channel_id' => 'kopikita_orders'],
                ];
        });
    }

    public function test_qa29_dua_token_mengirim_dua_push(): void
    {
        $this->fakeFcmSuccess();
        $order = $this->makeOrder(Order::STATUS_DIPROSES);
        $this->addToken('fcm_device_token_123456');
        $this->addToken('fcm_device_token_654321');

        Sanctum::actingAs($this->barista);
        $this->patchJson("/api/v1/admin/outlets/{$this->outlet->id}/orders/{$order->id}/status", [
            'status' => Order::STATUS_SIAP_DIAMBIL,
        ])->assertStatus(200);

        Http::assertSentCount(2);
    }

    public function test_qa29_pembatalan_staf_mengirim_payload_order_cancelled(): void
    {
        $this->fakeFcmSuccess();
        $order = $this->makeOrder(Order::STATUS_MENUNGGU);
        $this->addToken();

        Sanctum::actingAs($this->barista);
        $this->patchJson("/api/v1/admin/outlets/{$this->outlet->id}/orders/{$order->id}/status", [
            'status' => Order::STATUS_DIBATALKAN,
            'cancel_reason' => 'Stok bahan habis',
        ])->assertStatus(200);

        Http::assertSentCount(1);
        Http::assertSent(function (Request $request) {
            $message = $request->data()['message'];

            return $message['notification']['title'] === 'Pesanan AAAAAA Dibatalkan'
                && $message['notification']['body'] === 'KopiKita Sudirman Plaza: Stok bahan habis'
                && $message['data']['type'] === 'ORDER_CANCELLED'
                && $message['data']['cancel_reason'] === 'Stok bahan habis'
                && $message['data']['status'] === 'DIBATALKAN';
        });
    }

    public function test_qa30_unregistered_langsung_hapus_token_tanpa_retry(): void
    {
        Http::fake([
            'https://fcm.test/*' => Http::response([
                'error' => [
                    'status' => 'NOT_FOUND',
                    'details' => [['errorCode' => 'UNREGISTERED']],
                ],
            ], 404),
        ]);

        $order = $this->makeOrder(Order::STATUS_DIPROSES);
        $this->addToken();

        Sanctum::actingAs($this->barista);
        $this->patchJson("/api/v1/admin/outlets/{$this->outlet->id}/orders/{$order->id}/status", [
            'status' => Order::STATUS_SIAP_DIAMBIL,
        ])->assertStatus(200);

        Http::assertSentCount(1);
        $this->assertSame(0, UserDeviceToken::count());
    }

    public function test_qa30_error_transien_melempar_exception_untuk_retry_dan_token_tetap(): void
    {
        Queue::fake();
        Http::fake([
            'https://fcm.test/*' => Http::response('server error', 500),
        ]);

        $order = $this->makeOrder(Order::STATUS_DIPROSES);
        $this->addToken();

        $job = new SendOrderStatusPush($order->id, Order::STATUS_SIAP_DIAMBIL);

        $this->assertSame(3, $job->tries);
        $this->assertSame([30, 120, 300], $job->backoff);
        $this->assertSame(30, $job->timeout);

        try {
            $job->handle(app(FcmClient::class));
            $this->fail('FcmTransientException tidak dilempar.');
        } catch (FcmTransientException) {
            // Diharapkan: job akan di-retry oleh queue.
        }

        $this->assertSame(1, UserDeviceToken::count());
    }

    public function test_qa30_tanpa_token_dilewati_tanpa_kirim(): void
    {
        $this->fakeFcmSuccess();
        $order = $this->makeOrder(Order::STATUS_DIPROSES);

        Sanctum::actingAs($this->barista);
        $this->patchJson("/api/v1/admin/outlets/{$this->outlet->id}/orders/{$order->id}/status", [
            'status' => Order::STATUS_SIAP_DIAMBIL,
        ])->assertStatus(200);

        Http::assertNothingSent();
    }

    public function test_qa30_fcm_disabled_melewati_pengiriman(): void
    {
        config(['services.fcm.enabled' => false]);
        $this->fakeFcmSuccess();
        $order = $this->makeOrder(Order::STATUS_DIPROSES);
        $this->addToken();

        Sanctum::actingAs($this->barista);
        $this->patchJson("/api/v1/admin/outlets/{$this->outlet->id}/orders/{$order->id}/status", [
            'status' => Order::STATUS_SIAP_DIAMBIL,
        ])->assertStatus(200);

        Http::assertNothingSent();
    }

    public function test_qa31_transisi_lain_tidak_mengirim_push(): void
    {
        Queue::fake();

        $menunggu = $this->makeOrder(Order::STATUS_MENUNGGU);
        $siap = $this->makeOrder(Order::STATUS_SIAP_DIAMBIL);

        Sanctum::actingAs($this->barista);

        // MENUNGGU -> DIPROSES
        $this->patchJson("/api/v1/admin/outlets/{$this->outlet->id}/orders/{$menunggu->id}/status", [
            'status' => Order::STATUS_DIPROSES,
        ])->assertStatus(200);

        // SIAP_DIAMBIL -> SELESAI
        $this->patchJson("/api/v1/admin/outlets/{$this->outlet->id}/orders/{$siap->id}/status", [
            'status' => Order::STATUS_SELESAI,
        ])->assertStatus(200);

        Queue::assertNotPushed(SendOrderStatusPush::class);
    }

    public function test_qa31_pembatalan_mandiri_pelanggan_tidak_mengirim_push(): void
    {
        Queue::fake();

        $order = $this->makeOrder(Order::STATUS_MENUNGGU);

        Sanctum::actingAs($this->customer);
        $this->postJson("/api/v1/orders/{$order->id}/cancel", [
            'cancel_reason' => 'Salah pilih outlet',
        ])->assertStatus(200);

        Queue::assertNotPushed(SendOrderStatusPush::class);
    }
}
