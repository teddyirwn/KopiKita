<?php

namespace Tests\Feature\Api\V1;

use App\Models\Outlet;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AdminUserCrudTest extends TestCase
{
    use RefreshDatabase;

    private Outlet $outlet;
    private Outlet $outlet2;
    private User $admin;
    private User $barista;
    private User $customer;


    
    protected function setUp(): void
    {
        parent::setUp();


        Carbon::setTestNow(Carbon::parse('2026-11-27 10:00:00', 'Asia/Jakarta'));

        $this->outlet = Outlet::create([
            'code' => 'OUT-01',
            'name' => 'KopiKita Sudirman',
            'location_detail' => 'Jl. Sudirman',
            'open_time' => '07:00:00',
            'close_time' => '17:00:00',
            'is_active' => true,
        ]);

        $this->outlet2 = Outlet::create([
            'code' => 'OUT-02',
            'name' => 'KopiKita Kuningan',
            'location_detail' => 'Jl. Kuningan',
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

        $this->barista = User::create([
            'name' => 'Barista Sudirman',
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
    private function forgetAuth(): void
{
    // RequestGuard meng-cache user antar-request dalam satu test;
    // kosongkan guard sebelum request berikutnya agar token benar-benar dievaluasi.
    $this->app['auth']->forgetGuards();
}

    public function test_qa17_barista_dan_customer_ditolak_mengakses_manajemen_user(): void
    {

        Sanctum::actingAs($this->barista);
        $this->getJson('/api/v1/admin/users')->assertStatus(403)
            ->assertJsonPath('error.code', 'FORBIDDEN');
        $this->postJson('/api/v1/admin/users', [
            'name' => 'X',
            'email' => 'x@kopikita.test',
            'password' => 'password',
            'outlet_id' => $this->outlet->id,
        ])->assertStatus(403);

        Sanctum::actingAs($this->customer);
        $this->getJson('/api/v1/admin/users')->assertStatus(403)
            ->assertJsonPath('error.code', 'FORBIDDEN');
        $this->putJson("/api/v1/admin/users/{$this->barista->id}", [
            'name' => 'Hacked',
        ])->assertStatus(403);
        $this->deleteJson("/api/v1/admin/users/{$this->barista->id}")->assertStatus(403);
    }

    public function test_qa18_admin_buat_barista_validasi_dan_customer_tidak_bisa_diubah(): void
    {
        Sanctum::actingAs($this->admin);

        // Tanpa outlet_id -> 422 VALIDATION_ERROR
        $this->postJson('/api/v1/admin/users', [
            'name' => 'Barista Baru',
            'email' => 'baru@kopikita.test',
            'password' => 'password',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR');

        // role selain barista ditolak
        $this->postJson('/api/v1/admin/users', [
            'name' => 'Customer Palsu',
            'email' => 'palsu@kopikita.test',
            'password' => 'password',
            'outlet_id' => $this->outlet->id,
            'role' => 'customer',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR');

        // POST valid -> 201, role barista
        $this->postJson('/api/v1/admin/users', [
            'name' => 'Barista Baru',
            'email' => 'baru@kopikita.test',
            'phone_number' => '081299887766',
            'password' => 'password',
            'outlet_id' => $this->outlet->id,
         ])->assertStatus(201)
            ->assertJsonPath('data.role', 'barista')
            ->assertJsonPath('data.outlet_id', $this->outlet->id)
            ->assertJsonPath('data.is_active', true)
            ->assertJsonPath('data.outlet.code', 'OUT-01');

        // PUT / DELETE akun customer -> 403 USER_NOT_MANAGEABLE
        $this->putJson("/api/v1/admin/users/{$this->customer->id}", [
            'name' => 'Diubah',
        ])->assertStatus(403)
            ->assertJsonPath('error.code', 'USER_NOT_MANAGEABLE');

        $this->deleteJson("/api/v1/admin/users/{$this->customer->id}")
            ->assertStatus(403)
            ->assertJsonPath('error.code', 'USER_NOT_MANAGEABLE');

        // Daftar customer tetap bisa dibaca
        $response = $this->getJson('/api/v1/admin/users?role=customer')
            ->assertStatus(200);
        $this->assertDatabaseHas('users', [
            'id' => $this->customer->id,
            'role' => 'customer',
        ]);
        $this->assertNotSame(0, collect($response->json('data'))->where('id', $this->customer->id)->count());
    }

    public function test_qa19_token_barista_dicabut_saat_nonaktif_pindah_outlet_atau_password_diganti(): void
{
    $this->forgetAuth();
    $adminToken = $this->postJson('/api/v1/auth/login', [
        'email' => 'admin@kopikita.test',
        'password' => 'password',
    ])->assertStatus(200)->json('data.token');
    $adminPlain = explode('|', $adminToken, 2)[1];

    $this->forgetAuth();
    $login = $this->postJson('/api/v1/auth/login', [
        'email' => 'barista@kopikita.test',
        'password' => 'password',
    ])->assertStatus(200)->json('data');
    $plainText = explode('|', $login['token'], 2)[1];

    // 1) is_active false -> token dicabut
    $this->forgetAuth();
    $this->withToken($adminPlain)->putJson("/api/v1/admin/users/{$this->barista->id}", [
        'is_active' => false,
    ])->assertStatus(200);

    $this->forgetAuth();
    $this->withToken($plainText)->getJson('/api/v1/auth/me')->assertStatus(401);
    $this->assertDatabaseMissing('personal_access_tokens', [
        'tokenable_id' => $this->barista->id,
    ]);

    // reaktivasi utk tes berikutnya
    $this->forgetAuth();
    $this->withToken($adminPlain)->putJson("/api/v1/admin/users/{$this->barista->id}", [
        'is_active' => true,
    ])->assertStatus(200);

    // 2) ganti password -> token lama dicabut
    $this->forgetAuth();
    $login2 = $this->postJson('/api/v1/auth/login', [
        'email' => 'barista@kopikita.test',
        'password' => 'password',
    ])->assertStatus(200)->json('data');
    $plainText2 = explode('|', $login2['token'], 2)[1];

    $this->forgetAuth();
    $this->withToken($adminPlain)->putJson("/api/v1/admin/users/{$this->barista->id}", [
        'password' => 'passwordbaru123',
    ])->assertStatus(200);

    $this->forgetAuth();
    $this->withToken($plainText2)->getJson('/api/v1/auth/me')->assertStatus(401);

    // 3) pindah outlet -> token dicabut
    $this->forgetAuth();
    $login3 = $this->postJson('/api/v1/auth/login', [
        'email' => 'barista@kopikita.test',
        'password' => 'passwordbaru123',
    ])->assertStatus(200)->json('data');
    $plainText3 = explode('|', $login3['token'], 2)[1];

    $this->forgetAuth();
    $this->withToken($adminPlain)->putJson("/api/v1/admin/users/{$this->barista->id}", [
        'outlet_id' => $this->outlet2->id,
    ])->assertStatus(200);

    $this->forgetAuth();
    $this->withToken($plainText3)->getJson('/api/v1/auth/me')->assertStatus(401);
}

    public function test_qa19_admin_hapus_barista_soft_delete_dan_token_dicabut(): void
{
    $this->forgetAuth();
    $adminToken = $this->postJson('/api/v1/auth/login', [
        'email' => 'admin@kopikita.test',
        'password' => 'password',
    ])->assertStatus(200)->json('data.token');
    $adminPlain = explode('|', $adminToken, 2)[1];

    $this->forgetAuth();
    $login = $this->postJson('/api/v1/auth/login', [
        'email' => 'barista@kopikita.test',
        'password' => 'password',
    ])->assertStatus(200)->json('data');
    $plainText = explode('|', $login['token'], 2)[1];

    $this->forgetAuth();
    $this->withToken($adminPlain)->deleteJson("/api/v1/admin/users/{$this->barista->id}")
        ->assertStatus(200)
        ->assertJsonPath('data', null);

    $this->assertSoftDeleted('users', ['id' => $this->barista->id]);

    $this->forgetAuth();
    $this->withToken($plainText)->getJson('/api/v1/auth/me')->assertStatus(401);

    $this->forgetAuth();
    $this->withToken($adminPlain)->getJson("/api/v1/admin/users/{$this->barista->id}")
        ->assertStatus(404);
}

    public function test_daftar_user_menampilkan_barista_dan_customer_tanpa_admin_dan_berpaginasi(): void
    {
        Sanctum::actingAs($this->admin);

        $response = $this->getJson('/api/v1/admin/users?per_page=1')
            ->assertStatus(200);

        $ids = collect($response->json('data'))->pluck('id')->all();
        $this->assertNotContains($this->admin->id, $ids);

        $this->assertSame(1, $response->json('meta.pagination.per_page'));
        $this->assertSame(2, $response->json('meta.pagination.total'));
        $this->assertSame(1, $response->json('meta.pagination.current_page'));

        $this->assertArrayHasKey('is_active', $response->json('data.0'));
        $this->assertArrayHasKey('profile_photo_url', $response->json('data.0'));
    }

    public function test_filter_role_outlet_search_dan_akun_admin_detail_404(): void
    {
        Sanctum::actingAs($this->admin);

        // filter role
        $response = $this->getJson('/api/v1/admin/users?role=barista')
            ->assertStatus(200);
        $this->assertSame(1, $response->json('meta.pagination.total'));
        $this->assertSame('barista', $response->json('data.0.role'));

        // filter outlet_id
        $response = $this->getJson("/api/v1/admin/users?outlet_id={$this->outlet->id}")
            ->assertStatus(200);
        $this->assertSame(1, $response->json('meta.pagination.total'));

        // filter search by name
        $response = $this->getJson('/api/v1/admin/users?search=Pelanggan')
            ->assertStatus(200);
        $this->assertSame(1, $response->json('meta.pagination.total'));

        // search tidak ketemu -> total 0
        $this->getJson('/api/v1/admin/users?search=zzzz')
            ->assertStatus(200)
            ->assertJsonPath('meta.pagination.total', 0);

        // detail akun admin -> 404
        $this->getJson("/api/v1/admin/users/{$this->admin->id}")
            ->assertStatus(404);
    }
}