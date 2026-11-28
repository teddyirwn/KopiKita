<?php

namespace Tests\Feature\Api\V1;

use App\Mail\ResetPasswordOtpMail;
use App\Models\PasswordResetOtp;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;
use Tests\TestCase;

class PasswordResetTest extends TestCase
{
    use RefreshDatabase;

    private function makeUser(string $email, bool $active = true, string $role = 'customer'): User
    {
        return User::create([
            'name' => 'Pengguna Test',
            'email' => $email,
            'phone_number' => '081234567890',
            'password' => bcrypt('password'),
            'role' => $role,
            'is_active' => $active,
        ]);
    }

    private function makeOtp(string $email, string $otp = '123456', int $ttlMinutes = 10, int $attempts = 0): PasswordResetOtp
    {
        return PasswordResetOtp::create([
            'email' => $email,
            'otp_hash' => Hash::make($otp),
            'attempts' => $attempts,
            'expires_at' => now()->addMinutes($ttlMinutes),
            'last_sent_at' => now(),
        ]);
    }

    public function test_qa24_forgot_password_respons_identik_dan_mail_hanya_untuk_akun_aktif(): void
    {
        Mail::fake();
        $this->makeUser('aktif@kopikita.test');
        $this->makeUser('nonaktif@kopikita.test', false);

        $aktif = $this->postJson('/api/v1/auth/forgot-password', ['email' => 'aktif@kopikita.test'])
            ->assertStatus(200)
            ->assertJsonPath('message', 'Jika email terdaftar, kode OTP telah dikirim.')
            ->assertJsonPath('data.expires_in', 600)
            ->assertJsonPath('data.resend_after', 60);

        Mail::assertQueued(ResetPasswordOtpMail::class, 1);
        $this->assertDatabaseHas('password_reset_otps', ['email' => 'aktif@kopikita.test']);

        $tidakTerdaftar = $this->postJson('/api/v1/auth/forgot-password', ['email' => 'tidak@kopikita.test'])
            ->assertStatus(200);
        $nonaktif = $this->postJson('/api/v1/auth/forgot-password', ['email' => 'nonaktif@kopikita.test'])
            ->assertStatus(200);

        $this->assertSame($aktif->json('message'), $tidakTerdaftar->json('message'));
        $this->assertSame($aktif->json('message'), $nonaktif->json('message'));
        $this->assertSame($aktif->json('data'), $tidakTerdaftar->json('data'));

        Mail::assertQueued(ResetPasswordOtpMail::class, 1);
        $this->assertDatabaseMissing('password_reset_otps', ['email' => 'tidak@kopikita.test']);
        $this->assertDatabaseMissing('password_reset_otps', ['email' => 'nonaktif@kopikita.test']);
    }

    public function test_qa25_reset_dengan_otp_benar_mengganti_password_dan_mencabut_token(): void
    {
        $user = $this->makeUser('customer@kopikita.test');
        $user->createToken('device-a');
        $user->createToken('device-b');
        DB::table('user_device_tokens')->insert([
            'user_id' => $user->id,
            'token' => 'fcm_token_1',
            'platform' => 'android',
            'last_used_at' => now(),
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $this->makeOtp('customer@kopikita.test', '123456');

        $this->postJson('/api/v1/auth/reset-password', [
            'email' => 'customer@kopikita.test',
            'otp' => '123456',
            'password' => 'passwordbaru123',
            'password_confirmation' => 'passwordbaru123',
        ])->assertStatus(200)->assertJsonPath('data', null);

        $user->refresh();
        $this->assertTrue(Hash::check('passwordbaru123', $user->password));
        $this->assertDatabaseMissing('password_reset_otps', ['email' => 'customer@kopikita.test']);
        $this->assertSame(0, DB::table('personal_access_tokens')->where('tokenable_id', $user->id)->count());
        $this->assertSame(0, DB::table('user_device_tokens')->where('user_id', $user->id)->count());
    }

    public function test_qa25_otp_salah_lima_kali_menghanguskan_otp(): void
    {
        $this->makeUser('customer@kopikita.test');
        $this->makeOtp('customer@kopikita.test', '123456');

        for ($i = 1; $i <= 4; $i++) {
            $this->postJson('/api/v1/auth/reset-password', [
                'email' => 'customer@kopikita.test',
                'otp' => '000000',
                'password' => 'passwordbaru123',
                'password_confirmation' => 'passwordbaru123',
            ])->assertStatus(422)
                ->assertJsonPath('error.code', 'OTP_INVALID')
                ->assertJsonPath('error.details.remaining_attempts', 5 - $i);
        }

        $this->postJson('/api/v1/auth/reset-password', [
            'email' => 'customer@kopikita.test',
            'otp' => '000000',
            'password' => 'passwordbaru123',
            'password_confirmation' => 'passwordbaru123',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'OTP_ATTEMPTS_EXCEEDED');

        $this->assertDatabaseMissing('password_reset_otps', ['email' => 'customer@kopikita.test']);
    }

    public function test_qa25_otp_kedaluwarsa_dan_otp_tidak_ada(): void
    {
        $this->makeUser('customer@kopikita.test');
        $this->makeOtp('customer@kopikita.test', '123456', ttlMinutes: -1);

        $this->postJson('/api/v1/auth/reset-password', [
            'email' => 'customer@kopikita.test',
            'otp' => '123456',
            'password' => 'passwordbaru123',
            'password_confirmation' => 'passwordbaru123',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'OTP_EXPIRED');

        $this->assertDatabaseMissing('password_reset_otps', ['email' => 'customer@kopikita.test']);

        $this->postJson('/api/v1/auth/reset-password', [
            'email' => 'customer@kopikita.test',
            'otp' => '123456',
            'password' => 'passwordbaru123',
            'password_confirmation' => 'passwordbaru123',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'OTP_INVALID');
    }

    public function test_qa25_format_password_salah_tidak_memakan_percobaan_otp(): void
    {
        $this->makeUser('customer@kopikita.test');
        $this->makeOtp('customer@kopikita.test', '123456');

        $this->postJson('/api/v1/auth/reset-password', [
            'email' => 'customer@kopikita.test',
            'otp' => '123456',
            'password' => 'pendek',
            'password_confirmation' => 'pendek',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR');

        $this->assertDatabaseHas('password_reset_otps', [
            'email' => 'customer@kopikita.test',
            'attempts' => 0,
        ]);
    }

    public function test_qa26_forgot_password_rate_limit_membalas_envelope_429(): void
    {
        $this->makeUser('customer@kopikita.test');

        $this->postJson('/api/v1/auth/forgot-password', ['email' => 'customer@kopikita.test'])
            ->assertStatus(200);

        $response = $this->postJson('/api/v1/auth/forgot-password', ['email' => 'customer@kopikita.test']);

        $response->assertStatus(429)
            ->assertJsonPath('error.code', 'TOO_MANY_REQUESTS')
            ->assertJsonPath('success', false);
        $this->assertNotNull($response->json('error.details.retry_after_seconds'));
        $this->assertNotNull($response->headers->get('Retry-After'));
    }

    public function test_qa27_otp_tidak_bisa_dipakai_ulang_dan_password_lama_gagal(): void
    {
        $user = $this->makeUser('customer@kopikita.test');
        $user->createToken('lama');
        $this->makeOtp('customer@kopikita.test', '123456');

        $payload = [
            'email' => 'customer@kopikita.test',
            'otp' => '123456',
            'password' => 'passwordbaru123',
            'password_confirmation' => 'passwordbaru123',
        ];

        $this->postJson('/api/v1/auth/reset-password', $payload)->assertStatus(200);

        $this->postJson('/api/v1/auth/reset-password', $payload)
            ->assertStatus(422)
            ->assertJsonPath('error.code', 'OTP_INVALID');

        $this->postJson('/api/v1/auth/login', [
            'email' => 'customer@kopikita.test',
            'password' => 'password',
        ])->assertStatus(401)
            ->assertJsonPath('error.code', 'INVALID_CREDENTIALS');

        $this->postJson('/api/v1/auth/login', [
            'email' => 'customer@kopikita.test',
            'password' => 'passwordbaru123',
        ])->assertStatus(200);
    }
}
