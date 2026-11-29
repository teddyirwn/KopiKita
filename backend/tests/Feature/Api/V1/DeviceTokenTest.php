<?php

namespace Tests\Feature\Api\V1;

use App\Models\Outlet;
use App\Models\PasswordResetOtp;
use App\Models\User;
use App\Models\UserDeviceToken;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class DeviceTokenTest extends TestCase
{
    use RefreshDatabase;

    private const TOKEN_A = 'fcm_token_device_a_1234567890';

    private const TOKEN_B = 'fcm_token_device_b_1234567890';

    private function makeUser(string $role, string $email, ?Outlet $outlet = null): User
    {
        return User::create([
            'name' => 'User '.$role,
            'email' => $email,
            'phone_number' => $role === 'customer' ? '081234567890' : '081299998888',
            'password' => bcrypt('password'),
            'role' => $role,
            'outlet_id' => $outlet?->id,
        ]);
    }

    public function test_qa28_customer_daftar_dan_upsert_device_token(): void
    {
        $customer = $this->makeUser('customer', 'customer@kopikita.test');
        Sanctum::actingAs($customer);

        $this->postJson('/api/v1/device-tokens', [
            'token' => self::TOKEN_A,
            'platform' => 'android',
        ])->assertStatus(200)
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.platform', 'android')
            ->assertJsonStructure(['data' => ['id', 'platform', 'last_used_at']]);

        $this->assertDatabaseHas('user_device_tokens', [
            'user_id' => $customer->id,
            'token' => self::TOKEN_A,
            'platform' => 'android',
        ]);
        $this->assertSame(1, UserDeviceToken::count());
    }

    public function test_qa28_token_sama_di_perangkat_sama_berpindah_akun(): void
    {
        $customerA = $this->makeUser('customer', 'a@kopikita.test');
        $customerB = $this->makeUser('customer', 'b@kopikita.test');

        Sanctum::actingAs($customerA);
        $this->postJson('/api/v1/device-tokens', [
            'token' => self::TOKEN_A,
            'platform' => 'android',
        ])->assertStatus(200);

        Sanctum::actingAs($customerB);
        $this->postJson('/api/v1/device-tokens', [
            'token' => self::TOKEN_A,
            'platform' => 'ios',
        ])->assertStatus(200)
            ->assertJsonPath('data.platform', 'ios');

        $this->assertSame(1, UserDeviceToken::count());
        $this->assertDatabaseHas('user_device_tokens', [
            'token' => self::TOKEN_A,
            'user_id' => $customerB->id,
            'platform' => 'ios',
        ]);
        $this->assertDatabaseMissing('user_device_tokens', ['user_id' => $customerA->id]);
    }

    public function test_qa28_validasi_device_token(): void
    {
        Sanctum::actingAs($this->makeUser('customer', 'customer@kopikita.test'));

        $this->postJson('/api/v1/device-tokens', ['token' => 'pendek', 'platform' => 'android'])
            ->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR');

        $this->postJson('/api/v1/device-tokens', [
            'token' => str_repeat('a', 256),
            'platform' => 'android',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR');

        $this->postJson('/api/v1/device-tokens', [
            'token' => self::TOKEN_A,
            'platform' => 'windows',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR');
    }

    public function test_qa28_delete_idempoten_dan_hanya_milik_sendiri(): void
    {
        $customerA = $this->makeUser('customer', 'a@kopikita.test');
        $customerB = $this->makeUser('customer', 'b@kopikita.test');

        Sanctum::actingAs($customerA);
        $this->postJson('/api/v1/device-tokens', ['token' => self::TOKEN_A, 'platform' => 'android']);

        // Customer B tidak bisa menghapus token milik A, tetapi tetap 200 (idempoten).
        Sanctum::actingAs($customerB);
        $this->deleteJson('/api/v1/device-tokens', ['token' => self::TOKEN_A])
            ->assertStatus(200)
            ->assertJsonPath('data', null);
        $this->assertDatabaseHas('user_device_tokens', ['token' => self::TOKEN_A, 'user_id' => $customerA->id]);

        // Pemilik menghapus -> hilang.
        Sanctum::actingAs($customerA);
        $this->deleteJson('/api/v1/device-tokens', ['token' => self::TOKEN_A])
            ->assertStatus(200)
            ->assertJsonPath('data', null);
        $this->assertDatabaseMissing('user_device_tokens', ['token' => self::TOKEN_A]);

        // Ulang tetap 200.
        $this->deleteJson('/api/v1/device-tokens', ['token' => self::TOKEN_A])
            ->assertStatus(200)
            ->assertJsonPath('data', null);
    }

    public function test_qa28_non_customer_ditolak_403(): void
    {
        $outlet = Outlet::create([
            'code' => 'OUT-01',
            'name' => 'KopiKita Sudirman',
            'location_detail' => 'Jl. Sudirman',
            'open_time' => '07:00:00',
            'close_time' => '17:00:00',
            'is_active' => true,
        ]);
        $barista = $this->makeUser('barista', 'barista@kopikita.test', $outlet);
        $admin = $this->makeUser('admin', 'admin@kopikita.test');

        foreach ([$barista, $admin] as $staff) {
            Sanctum::actingAs($staff);
            $this->postJson('/api/v1/device-tokens', ['token' => self::TOKEN_A, 'platform' => 'android'])
                ->assertStatus(403)
                ->assertJsonPath('error.code', 'FORBIDDEN');
            $this->deleteJson('/api/v1/device-tokens', ['token' => self::TOKEN_A])
                ->assertStatus(403)
                ->assertJsonPath('error.code', 'FORBIDDEN');
        }
    }

    public function test_qa28_reset_password_menghapus_semua_device_token_user(): void
    {
        $customer = $this->makeUser('customer', 'customer@kopikita.test');
        DB::table('user_device_tokens')->insert([
            ['user_id' => $customer->id, 'token' => self::TOKEN_A, 'platform' => 'android', 'last_used_at' => now(), 'created_at' => now(), 'updated_at' => now()],
            ['user_id' => $customer->id, 'token' => self::TOKEN_B, 'platform' => 'ios', 'last_used_at' => now(), 'created_at' => now(), 'updated_at' => now()],
        ]);

        PasswordResetOtp::create([
            'email' => $customer->email,
            'otp_hash' => Hash::make('123456'),
            'attempts' => 0,
            'expires_at' => now()->addMinutes(10),
            'last_sent_at' => now(),
        ]);

        $this->postJson('/api/v1/auth/reset-password', [
            'email' => $customer->email,
            'otp' => '123456',
            'password' => 'passwordbaru123',
            'password_confirmation' => 'passwordbaru123',
        ])->assertStatus(200);

        $this->assertSame(0, UserDeviceToken::where('user_id', $customer->id)->count());
    }
}
