<?php

namespace App\Services\Fcm;

use Illuminate\Http\Client\Response;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;

class FcmClient
{
    private const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

    private const TOKEN_CACHE_MINUTES = 50;

    /**
     * Kirim satu pesan ke satu device token melalui FCM HTTP v1.
     *
     * @param  array<string, mixed>  $message  Payload "message" FCM (tanpa kunci token).
     *
     * @throws FcmTokenUnregisteredException token mati/tidak terdaftar (hapus, tanpa retry)
     * @throws FcmTransientException kegagalan sementara (biarkan job retry)
     */
    public function sendToToken(string $deviceToken, array $message): void
    {
        $url = rtrim((string) config('services.fcm.base_url'), '/')
            .'/v1/projects/'.config('services.fcm.project_id').'/messages:send';

        $response = Http::withToken($this->accessToken())
            ->timeout(15)
            ->post($url, [
                'message' => ['token' => $deviceToken] + $message,
            ]);

        if ($response->successful()) {
            return;
        }

        if ($this->isUnregistered($response)) {
            throw new FcmTokenUnregisteredException('FCM token tidak terdaftar.');
        }

        throw new FcmTransientException('FCM HTTP '.$response->status().': '.$response->body());
    }

    private function isUnregistered(Response $response): bool
    {
        if ($response->status() === 404) {
            return true;
        }

        if ($response->status() !== 400) {
            return false;
        }

        $payload = $response->json();

        return data_get($payload, 'error.details.0.errorCode') === 'UNREGISTERED'
            || str_contains(strtoupper((string) $response->body()), 'UNREGISTERED');
    }

    private function accessToken(): string
    {
        $projectId = (string) config('services.fcm.project_id');

        return Cache::remember(
            'fcm:access_token:'.$projectId,
            now()->addMinutes(self::TOKEN_CACHE_MINUTES),
            fn () => $this->requestAccessToken()
        );
    }

    private function requestAccessToken(): string
    {
        $path = (string) config('services.fcm.credentials_path');

        if ($path === '' || ! is_file($path)) {
            throw new FcmTransientException('Kredensial FCM tidak ditemukan: '.$path);
        }

        $credentials = json_decode((string) file_get_contents($path), true);

        if (! is_array($credentials)
            || empty($credentials['client_email'])
            || empty($credentials['private_key'])
            || empty($credentials['token_uri'])) {
            throw new FcmTransientException('Kredensial FCM tidak valid.');
        }

        $now = time();
        $claims = [
            'iss' => $credentials['client_email'],
            'scope' => self::SCOPE,
            'aud' => $credentials['token_uri'],
            'iat' => $now,
            'exp' => $now + 3600,
        ];

        $assertion = $this->signJwt($claims, (string) $credentials['private_key']);

        $response = Http::asForm()
            ->timeout(15)
            ->post((string) $credentials['token_uri'], [
                'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                'assertion' => $assertion,
            ]);

        $token = $response->json('access_token');

        if (! $response->successful() || ! is_string($token) || $token === '') {
            throw new FcmTransientException('Gagal memperoleh access token FCM: '.$response->body());
        }

        return $token;
    }

    /**
     * @param  array<string, mixed>  $claims
     */
    private function signJwt(array $claims, string $privateKey): string
    {
        $signingInput = $this->base64UrlEncode(json_encode(['alg' => 'RS256', 'typ' => 'JWT']))
            .'.'.$this->base64UrlEncode(json_encode($claims));

        $signature = '';
        if (! openssl_sign($signingInput, $signature, $privateKey, OPENSSL_ALGO_SHA256)) {
            throw new FcmTransientException('Gagal menandatangani JWT FCM.');
        }

        return $signingInput.'.'.$this->base64UrlEncode($signature);
    }

    private function base64UrlEncode(string $value): string
    {
        return rtrim(strtr(base64_encode($value), '+/', '-_'), '=');
    }
}
