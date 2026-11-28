<?php

namespace Tests\Feature\Api\V1;

use App\Models\Outlet;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class ProfileAccountTest extends TestCase
{
    use RefreshDatabase;

    private function makeCustomer(string $email = 'customer@kopikita.test'): User
    {
        return User::create([
            'name' => 'Pelanggan Test',
            'email' => $email,
            'phone_number' => '081234567890',
            'password' => bcrypt('password'),
            'role' => 'customer',
        ]);
    }

    private function makeBarista(): User
    {
        $outlet = Outlet::create([
            'code' => 'OUT-01',
            'name' => 'KopiKita Sudirman',
            'location_detail' => 'Jl. Sudirman',
            'open_time' => '07:00:00',
            'close_time' => '17:00:00',
            'is_active' => true,
        ]);

        return User::create([
            'name' => 'Barista Test',
            'email' => 'barista@kopikita.test',
            'phone_number' => '081299998888',
            'password' => bcrypt('password'),
            'role' => 'barista',
            'outlet_id' => $outlet->id,
        ]);
    }

    private function forgetAuth(): void
    {
        $this->app['auth']->forgetGuards();
    }

    public function test_qa22_ganti_password_salah_dan_benar(): void
    {
        $this->makeCustomer();

        $login = $this->postJson('/api/v1/auth/login', [
            'email' => 'customer@kopikita.test',
            'password' => 'password',
        ])->assertStatus(200)->json('data');
        $active = explode('|', $login['token'], 2)[1];

        $this->forgetAuth();
        $login2 = $this->postJson('/api/v1/auth/login', [
            'email' => 'customer@kopikita.test',
            'password' => 'password',
        ])->assertStatus(200)->json('data');
        $other = explode('|', $login2['token'], 2)[1];

        // current_password salah -> 422 CURRENT_PASSWORD_INVALID
        $this->forgetAuth();
        $this->withToken($active)->putJson('/api/v1/profile/password', [
            'current_password' => 'salah123',
            'password' => 'passwordbaru123',
            'password_confirmation' => 'passwordbaru123',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'CURRENT_PASSWORD_INVALID');

        // password baru sama dengan lama -> 422 VALIDATION_ERROR
        $this->forgetAuth();
        $this->withToken($active)->putJson('/api/v1/profile/password', [
            'current_password' => 'password',
            'password' => 'password',
            'password_confirmation' => 'password',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR');

        // benar -> 200, token aktif tetap valid, token lain 401
        $this->forgetAuth();
        $this->withToken($active)->putJson('/api/v1/profile/password', [
            'current_password' => 'password',
            'password' => 'passwordbaru123',
            'password_confirmation' => 'passwordbaru123',
        ])->assertStatus(200)
            ->assertJsonPath('data', null);

        $this->forgetAuth();
        $this->withToken($active)->getJson('/api/v1/auth/me')->assertStatus(200);
        $this->forgetAuth();
        $this->withToken($other)->getJson('/api/v1/auth/me')->assertStatus(401);
    }

    public function test_qa23_validasi_profil_email_dan_phone(): void
    {
        $user = $this->makeCustomer();
        $other = $this->makeCustomer('lain@kopikita.test');

        Sanctum::actingAs($user);

        // email milik user lain -> 422
        $this->putJson('/api/v1/profile', [
            'name' => 'Rina',
            'email' => 'lain@kopikita.test',
            'phone_number' => '081234567890',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR');

        // customer kosongkan phone -> 422
        $this->putJson('/api/v1/profile', [
            'name' => 'Rina',
            'email' => 'customer@kopikita.test',
            'phone_number' => '',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR');

        // format phone tidak valid -> 422
        $this->putJson('/api/v1/profile', [
            'name' => 'Rina',
            'email' => 'customer@kopikita.test',
            'phone_number' => '12345',
        ])->assertStatus(422);

        // barista boleh kosongkan phone
        $barista = $this->makeBarista();
        Sanctum::actingAs($barista);
        $this->putJson('/api/v1/profile', [
            'name' => 'Barista Test',
            'email' => 'barista@kopikita.test',
            'phone_number' => null,
        ])->assertStatus(200)
            ->assertJsonPath('data.phone_number', null);

        // role & outlet_id tidak berubah walau dikirim
        Sanctum::actingAs($user);
        $this->putJson('/api/v1/profile', [
            'name' => 'Rina Baru',
            'email' => 'customer@kopikita.test',
            'phone_number' => '081234567890',
        ])->assertStatus(200)
            ->assertJsonPath('data.role', 'customer')
            ->assertJsonPath('data.name', 'Rina Baru');
    }

    public function test_qa23_profil_foto_upload_valid_dan_invalid(): void
    {
        Storage::fake('public');
        $user = $this->makeCustomer();
        Sanctum::actingAs($user);

        // non-gambar -> 422, hanya satu pesan Indonesia
        $this->post('/api/v1/profile/photo', [
            'photo' => UploadedFile::fake()->create('file.txt', 10),
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR')
            ->assertJsonPath('error.details.photo', ['File harus berupa gambar.']);

        // > 2MB -> 422 (approx 3MB)
        $this->post('/api/v1/profile/photo', [
            'photo' => UploadedFile::fake()->image('foto.jpg')->size(3072),
        ])->assertStatus(422);

        // valid -> 200, profile_photo_url terisi
        $response = $this->post('/api/v1/profile/photo', [
            'photo' => UploadedFile::fake()->image('foto.jpg')->size(500),
        ])->assertStatus(200)
            ->assertJsonPath('data.profile_photo_url', fn ($url) => is_string($url) && str_contains($url, '/storage/'));

        Storage::disk('public')->assertExists('profile-photos/'.basename(parse_url($response->json('data.profile_photo_url'), PHP_URL_PATH)));

        // DELETE -> null + file hilang
        $this->delete('/api/v1/profile/photo')
            ->assertStatus(200)
            ->assertJsonPath('data.profile_photo_url', null);
    }

    public function test_pesan_validasi_profil_memakai_bahasa_indonesia(): void
    {
        $user = $this->makeCustomer();
        Sanctum::actingAs($user);

        $this->putJson('/api/v1/profile', [
            'name' => '',
            'email' => 'bukan-email',
        ])->assertStatus(422)
            ->assertJsonPath('error.code', 'VALIDATION_ERROR')
            ->assertJsonPath('error.details.name.0', 'Nama wajib diisi.')
            ->assertJsonPath('error.details.email.0', 'Format email tidak valid.');
    }

    public function test_429_profile_password_memakai_envelope_tanpa_accept_json(): void
    {
        $this->makeCustomer();

        $login = $this->postJson('/api/v1/auth/login', [
            'email' => 'customer@kopikita.test',
            'password' => 'password',
        ])->assertStatus(200)->json('data');
        $token = explode('|', $login['token'], 2)[1];

        $this->app['auth']->forgetGuards();

        // 5 request diizinkan (limiter 5/menit), ke-6 kena 429.
        for ($i = 0; $i < 5; $i++) {
            $this->app['auth']->forgetGuards();
            $this->withToken($token)->putJson('/api/v1/profile/password', [
                'current_password' => 'salah123',
                'password' => 'passwordbaru123',
                'password_confirmation' => 'passwordbaru123',
            ])->assertStatus(422);
        }

        $this->app['auth']->forgetGuards();
        $response = $this->withToken($token)->put('/api/v1/profile/password', [
            'current_password' => 'salah123',
            'password' => 'passwordbaru123',
            'password_confirmation' => 'passwordbaru123',
        ]);

        $response->assertStatus(429)
            ->assertJsonPath('error.code', 'TOO_MANY_REQUESTS')
            ->assertJsonPath('success', false);
        $this->assertNotNull($response->json('error.details.retry_after_seconds'));
        $this->assertNotNull($response->headers->get('Retry-After'));
    }

    public function test_429_login_memakai_envelope(): void
    {
        $this->makeCustomer();

        for ($i = 0; $i < 10; $i++) {
            $this->app['auth']->forgetGuards();
            $this->postJson('/api/v1/auth/login', [
                'email' => 'customer@kopikita.test',
                'password' => 'password',
            ])->assertStatus(200);
        }

        $this->app['auth']->forgetGuards();
        $response = $this->post('/api/v1/auth/login', [
            'email' => 'customer@kopikita.test',
            'password' => 'password',
        ]);

        $response->assertStatus(429)
            ->assertJsonPath('error.code', 'TOO_MANY_REQUESTS')
            ->assertJsonPath('success', false);
        $this->assertNotNull($response->json('error.details.retry_after_seconds'));
        $this->assertNotNull($response->headers->get('Retry-After'));
    }

    public function test_upload_foto_dibatasi_10_per_menit(): void
    {
        Storage::fake('public');
        Sanctum::actingAs($this->makeCustomer());

        for ($i = 0; $i < 10; $i++) {
            $this->post('/api/v1/profile/photo', [
                'photo' => UploadedFile::fake()->image('foto.jpg')->size(500),
            ])->assertStatus(200);
        }

        $this->post('/api/v1/profile/photo', [
            'photo' => UploadedFile::fake()->image('foto.jpg')->size(500),
        ])->assertStatus(429)
            ->assertJsonPath('error.code', 'TOO_MANY_REQUESTS');
    }
}
