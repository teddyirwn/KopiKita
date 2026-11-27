<?php
/**
 * Smoke test Mock API KopiKita.
 * Jalankan server dulu:   php -S 127.0.0.1:4010 mock-api/server.php
 * Lalu:                  php mock-api/smoke.php [BASE_URL]
 * Default BASE_URL: http://127.0.0.1:4010/api/v1
 *
 * Skrip menyentuh state.local.json (reset di awal & akhir), aman dijalankan berulang.
 */

declare(strict_types=1);

$base = $argv[1] ?? 'http://127.0.0.1:4010/api/v1';
$failures = [];

function req(string $method, string $path, ?array $payload = null, string $token = '', array $headers = []): array
{
    global $base;
    $options = [
        'http' => [
            'method' => $method,
            'ignore_errors' => true,
            'content' => ($payload === null ? '' : json_encode($payload)),
            'header' => 'Content-Type: application/json' .
                ($token !== '' ? "\r\nAuthorization: Bearer {$token}" : ''),
        ],
    ];
    foreach ($headers as $k => $v) {
        $options['http']['header'] .= "\r\n{$k}: {$v}";
    }

    $body = @file_get_contents($base . $path, false, stream_context_create($options));
    $status = 0;
    $retryAfter = null;
    foreach ($http_response_header ?? [] as $line) {
        if (preg_match('#^HTTP/\S+\s+(\d{3})#', $line, $m)) {
            $status = (int) $m[1];
        }
        if (stripos($line, 'Retry-After:') === 0) {
            $retryAfter = trim(substr($line, strlen('Retry-After:')));
        }
    }

    $decoded = ($body === false || trim((string) $body) === '') ? null : json_decode((string) $body, true);

    return ['status' => $status, 'data' => $decoded, 'retry_after' => $retryAfter];
}

function check(bool $condition, string $label): void
{
    global $failures;
    if ($condition) {
        echo "  ok  {$label}\n";
    } else {
        $failures[] = $label;
        echo "  FAIL {$label}\n";
    }
}

function expectError(array $r, string $code, int $http, string $label): void
{
    check(
        $r['status'] === $http && ($r['data']['error']['code'] ?? null) === $code,
        "{$label} -> {$code} ({$http})"
    );
}

// ---------------------------------------------------------------------------

echo "== reset ==\n";
$r = req('POST', '/_mock/reset');
check($r['status'] === 200, 'reset');

echo "== katalog publik ==\n";
$r = req('GET', '/outlets');
check($r['status'] === 200 && is_array($r['data']['data']) && count($r['data']['data']) === 3, 'GET /outlets = 3');
check(isset($r['data']['data'][0]['is_active']) && !isset($r['data']['data'][0]['is_open_now']), 'outlet pakai is_active');

$r = req('GET', '/categories');
check(count($r['data']['data'] ?? []) === 4, 'GET /categories = 4');

$r = req('GET', '/outlets/1/menus');
check(count($r['data']['data']['menus'] ?? []) === 12, 'GET /outlets/1/menus = 12');
check(isset($r['data']['data']['menus'][0]['is_available']) && isset($r['data']['data']['menus'][0]['category']), 'menu punya is_available & category');

$r = req('GET', '/outlets/999/menus');
expectError($r, 'RESOURCE_NOT_FOUND', 404, 'menu outlet tak dikenal');

echo "== auth ==\n";
$r = req('POST', '/auth/register', ['name' => 'Budi Santoso', 'email' => 'customer1@kopikita.test', 'phone_number' => '081234567890', 'password' => 'password123']);
expectError($r, 'VALIDATION_ERROR', 422, 'register email duplikat');

$r = req('POST', '/auth/register', ['name' => 'Dewi', 'email' => 'dewi@mail.test', 'phone_number' => '081299887766', 'password' => 'rahasia123']);
check($r['status'] === 201 && str_starts_with((string) $r['data']['data']['token'], 'mock_token_'), 'register baru 201 + token');
check(array_key_exists('profile_photo_url', $r['data']['data']['user'] ?? []), 'user punya profile_photo_url');

$r = req('POST', '/auth/login', ['email' => 'customer1@kopikita.test', 'password' => 'salah']);
expectError($r, 'INVALID_CREDENTIALS', 401, 'login password salah');

$r = req('POST', '/auth/login', ['email' => 'customer1@kopikita.test', 'password' => 'password']);
$customerToken = $r['data']['data']['token'] ?? '';
check($customerToken !== '', 'login customer1');

$r = req('POST', '/auth/login', ['email' => 'barista.sudirman@kopikita.test', 'password' => 'password']);
$baristaToken = $r['data']['data']['token'] ?? '';
check($customerToken !== '', 'login barista sudirman');

$r = req('POST', '/auth/login', ['email' => 'barista.kuningan@kopikita.test', 'password' => 'password']);
$baristaKuninganToken = $r['data']['data']['token'] ?? '';

$r = req('POST', '/auth/login', ['email' => 'admin@kopikita.test', 'password' => 'password']);
$adminToken = $r['data']['data']['token'] ?? '';

$r = req('POST', '/auth/login', ['email' => 'customer2@kopikita.test', 'password' => 'password']);
$customer2Token = $r['data']['data']['token'] ?? '';

$r = req('GET', '/auth/me', null, $customerToken);
check(array_key_exists('profile_photo_url', $r['data']['data'] ?? []), 'GET /auth/me');

$r = req('GET', '/orders');
expectError($r, 'UNAUTHENTICATED', 401, 'tanpa token di /orders');

echo "== pesanan pelanggan ==\n";
$r = req('GET', '/orders?group=active', null, $customerToken);
check(count($r['data']['data'] ?? []) === 2, 'GET /orders?group=active (Budi) = 2');
check(isset($r['data']['data'][0]['items'][0]['menu_name']) && !isset($r['data']['data'][0]['items'][0]['menu_name_snapshot']), 'item order pakai menu_name');
check(array_key_exists('cancel_reason', $r['data']['data'][0]) && array_key_exists('cancelled_at', $r['data']['data'][0]), 'order punya cancel_reason & cancelled_at');

$r = req('POST', '/orders', ['outlet_id' => 1, 'items' => [['menu_id' => 1, 'quantity' => 6]]], $customer2Token, ['X-Mock-Open-Outlet' => '1']);
expectError($r, 'MAX_QUANTITY_EXCEEDED', 422, 'qty 6 ditolak');

$r = req('POST', '/orders', ['outlet_id' => 1, 'items' => [['menu_id' => 1, 'quantity' => 3], ['menu_id' => 1, 'quantity' => 3]]], $customer2Token, ['X-Mock-Open-Outlet' => '1']);
expectError($r, 'MAX_QUANTITY_EXCEEDED', 422, 'item duplikat dijumlahkan (3+3)');

$r = req('POST', '/orders', ['outlet_id' => 1, 'pickup_date' => date('Y-m-d', strtotime('+1 day')), 'items' => [['menu_id' => 1, 'quantity' => 1]]], $customer2Token, ['X-Mock-Open-Outlet' => '1']);
expectError($r, 'PICKUP_DATE_INVALID', 422, 'pickup besok ditolak');

$r = req('POST', '/orders', ['outlet_id' => 1, 'customer_note' => 'Tes smoke', 'items' => [['menu_id' => 1, 'quantity' => 1], ['menu_id' => 2, 'quantity' => 1]]], $customer2Token, ['X-Mock-Open-Outlet' => '1']);
check($r['status'] === 201 && $r['data']['data']['status'] === 'MENUNGGU' && $r['data']['data']['cancel_reason'] === null, 'POST /orders 201 (MENUNGGU)');
check(!isset($r['data']['data']['items'][0]['unit_price_snapshot']) && $r['data']['data']['items'][0]['unit_price'] === 22000, 'item pakai unit_price snapshot');
$newOrderId = $r['data']['data']['id'] ?? 0;

$r = req('POST', "/orders/{$newOrderId}/cancel", ['cancel_reason' => 'x'], $customer2Token);
expectError($r, 'VALIDATION_ERROR', 422, 'cancel reason < 5 huruf');

$r = req('POST', "/orders/{$newOrderId}/cancel", ['cancel_reason' => 'Mau diganti menu lain'], $customer2Token);
check($r['status'] === 200 && $r['data']['data']['status'] === 'DIBATALKAN' && $r['data']['data']['cancel_reason'] !== null, 'cancel valid -> DIBATALKAN');

$r = req('POST', "/orders/{$newOrderId}/cancel", ['cancel_reason' => 'Udah dibatalkan'], $customer2Token);
expectError($r, 'ORDER_CANNOT_BE_CANCELLED', 422, 'cancel dua kali ditolak');

$r = req('POST', '/orders', ['outlet_id' => 1, 'items' => [['menu_id' => 1, 'quantity' => 2]]], $customer2Token, ['X-Mock-Open-Outlet' => '1', 'X-Mock-Scenario' => 'OUTLET_CLOSED']);
expectError($r, 'OUTLET_CLOSED', 422, 'skenario OUTLET_CLOSED');

$r = req('POST', '/orders', ['outlet_id' => 1, 'items' => [['menu_id' => 1, 'quantity' => 2]]], $customer2Token, ['X-Mock-Open-Outlet' => '1', 'X-Mock-Scenario' => 'MENU_UNAVAILABLE']);
expectError($r, 'MENU_UNAVAILABLE', 422, 'skenario MENU_UNAVAILABLE');

$r = req('POST', '/orders', ['outlet_id' => 1, 'items' => [['menu_id' => 1, 'quantity' => 1]]], $customer2Token, ['X-Mock-Scenario' => 'TOO_MANY_REQUESTS']);
expectError($r, 'TOO_MANY_REQUESTS', 429, 'skenario TOO_MANY_REQUESTS');
check($r['retry_after'] !== null, 'header Retry-After ada');

echo "== operasional barista ==\n";
$r = req('GET', '/admin/outlets/1/orders', null, $baristaToken);
check($r['status'] === 200 && is_array($r['data']['data']), 'antrean outlet 1');
check(isset($r['data']['data'][0]['customer']) && isset($r['data']['data'][0]['items']), 'antrean memuat customer & items');

$r = req('GET', '/admin/outlets/1/orders', null, $baristaKuninganToken);
expectError($r, 'OUTLET_MISMATCH', 403, 'barista kuningan ke outlet 1');

$r = req('PATCH', '/admin/outlets/1/orders/101/status', ['status' => 'DIPROSES'], $baristaToken);
check($r['status'] === 200 && $r['data']['data']['status'] === 'DIPROSES' && isset($r['data']['data']['items'][0]['menu_name']), 'status 101 -> DIPROSES (resource penuh)');

$r = req('PATCH', '/admin/outlets/1/orders/102/status', ['status' => 'DIBATALKAN', 'cancel_reason' => 'Alasan panjang dari barista'], $baristaToken);
expectError($r, 'ORDER_CANNOT_BE_CANCELLED', 422, 'batalkan dari DIPROSES ditolak');

$r = req('PATCH', '/admin/outlets/1/orders/102/status', ['status' => 'SIAP_DIAMBIL'], $baristaToken);
check($r['status'] === 200 && $r['data']['data']['status'] === 'SIAP_DIAMBIL', 'status 102 -> SIAP_DIAMBIL');

$r = req('PATCH', '/admin/outlets/1/orders/101/status', ['status' => 'MENUNGGU'], $baristaToken);
expectError($r, 'INVALID_STATUS_TRANSITION', 422, 'maju-mundur status ditolak');

$r = req('PATCH', '/admin/outlets/1/menus/7/availability', ['is_available' => false], $baristaToken);
check($r['status'] === 200 && $r['data']['data']['is_available'] === false, 'toggle menu 7 habis');
$r = req('GET', '/outlets/1/menus?category_id=3', null, $customerToken);
$matcha = array_values(array_filter($r['data']['data']['menus'] ?? [], static fn(array $m): bool => $m['id'] === 7));
check(($matcha[0]['is_available'] ?? true) === false, 'katalog mencerminkan menu 7 habis');
req('PATCH', '/admin/outlets/1/menus/7/availability', ['is_available' => true], $baristaToken);

$r = req('GET', '/admin/orders/history', null, $baristaKuninganToken);
check($r['status'] === 200 && isset($r['data']['meta']['pagination']), 'history barista + pagination');

$r = req('GET', '/admin/orders/101', null, $baristaToken);
check($r['status'] === 200 && isset($r['data']['data']['status_logs'][0]['changed_by']), 'GET /admin/orders/101 + status_logs');

$r = req('GET', '/admin/orders/101', null, $baristaKuninganToken);
expectError($r, 'OUTLET_MISMATCH', 403, 'detail order outlet lain');

echo "== admin: user/outlet/kategori/menu ==\n";
$r = req('GET', '/admin/users', null, $adminToken);
check($r['status'] === 200 && isset($r['data']['meta']['pagination']['total']), 'GET /admin/users + pagination');

$r = req('POST', '/admin/users', ['name' => 'Barista Baru', 'email' => 'baru@kopikita.test', 'phone_number' => '081299887700', 'password' => 'rahasia123', 'outlet_id' => 1], $adminToken);
check($r['status'] === 201 && $r['data']['data']['role'] === 'barista', 'POST /admin/users 201');

$r = req('PUT', '/admin/users/1', ['name' => 'Budi S'], $adminToken);
expectError($r, 'USER_NOT_MANAGEABLE', 403, 'ubah customer ditolak');

$r = req('DELETE', '/admin/users/1', null, $adminToken);
expectError($r, 'USER_NOT_MANAGEABLE', 403, 'hapus customer ditolak');

$r = req('POST', '/admin/outlets', ['code' => 'OUT-99', 'name' => 'KopiKita Bandung', 'location_detail' => 'Jl. Dago', 'open_time' => '08:00', 'close_time' => '20:00'], $adminToken);
check($r['status'] === 201 && $r['data']['data']['open_time'] === '08:00:00', 'POST /admin/outlets 201');
$newOutletId = $r['data']['data']['id'];

$r = req('DELETE', "/admin/outlets/{$newOutletId}", null, $adminToken);
check($r['status'] === 200 && $r['data']['data'] === null, 'DELETE outlet baru ok');

$r = req('DELETE', '/admin/outlets/1', null, $adminToken);
expectError($r, 'OUTLET_IN_USE', 422, 'hapus outlet ber-pesanan ditolak');

$r = req('POST', '/admin/categories', ['name' => 'Snack Ringan'], $adminToken);
check($r['status'] === 201 && $r['data']['data']['slug'] === 'snack-ringan', 'POST /admin/categories 201');

$r = req('DELETE', '/admin/categories/1', null, $adminToken);
expectError($r, 'CATEGORY_IN_USE', 422, 'hapus kategori ber-menu ditolak');

$r = req('POST', '/admin/menus', ['category_id' => 4, 'code' => 'MN-99', 'name' => 'Pisang Goreng', 'base_price' => 12000], $adminToken);
check($r['status'] === 201 && $r['data']['data']['base_price'] === 12000, 'POST /admin/menus 201');
$newMenuId = $r['data']['data']['id'];

$r = req('PUT', "/admin/menus/{$newMenuId}", ['base_price' => 13000], $adminToken);
check($r['status'] === 200 && $r['data']['data']['base_price'] === 13000, 'PUT /admin/menus');

$r = req('DELETE', "/admin/menus/{$newMenuId}", null, $adminToken);
check($r['status'] === 200 && $r['data']['data'] === null, 'DELETE /admin/menus');

echo "== reset password OTP & profil ==\n";
$r = req('POST', '/auth/forgot-password', ['email' => 'customer1@kopikita.test']);
check($r['status'] === 200 && $r['data']['data']['expires_in'] === 600, 'forgot-password (anti-enumerasi 200)');

$r = req('POST', '/auth/reset-password', ['email' => 'customer1@kopikita.test', 'otp' => '000000', 'password' => 'passwordbaru1', 'password_confirmation' => 'passwordbaru1']);
expectError($r, 'OTP_INVALID', 422, 'OTP salah');

$r = req('PUT', '/profile', ['name' => 'Budi Baru', 'email' => 'customer1@kopikita.test', 'phone_number' => '081234567890'], $customerToken);
check($r['status'] === 200 && $r['data']['data']['name'] === 'Budi Baru', 'PUT /profile');

$r = req('PUT', '/profile/password', ['current_password' => 'salah', 'password' => 'passwordbaru1', 'password_confirmation' => 'passwordbaru1'], $customerToken);
expectError($r, 'CURRENT_PASSWORD_INVALID', 422, 'password lama salah');

$r = req('POST', '/profile/photo', [], $customerToken);
expectError($r, 'VALIDATION_ERROR', 422, 'photo tanpa file');

echo "== device tokens (FCM) ==\n";
$r = req('POST', '/device-tokens', ['token' => 'fcm_test_token_1234567890', 'platform' => 'android'], $customerToken);
check($r['status'] === 200 && ($r['data']['data']['platform'] ?? null) === 'android', 'POST /device-tokens customer');

$r = req('POST', '/device-tokens', ['token' => 'fcm_test_token_1234567890', 'platform' => 'android'], $baristaToken);
expectError($r, 'FORBIDDEN', 403, 'POST /device-tokens non-customer');

$r = req('POST', '/device-tokens', ['token' => 'fcm_test_token_1234567890', 'platform' => 'web'], $customerToken);
expectError($r, 'VALIDATION_ERROR', 422, 'POST /device-tokens platform invalid');

$r = req('DELETE', '/device-tokens', ['token' => 'fcm_test_token_1234567890'], $customerToken);
check($r['status'] === 200 && $r['data']['data'] === null, 'DELETE /device-tokens customer');

$r = req('DELETE', '/device-tokens', ['token' => 'fcm_test_token_1234567890'], $customerToken);
check($r['status'] === 200 && $r['data']['data'] === null, 'DELETE /device-tokens idempoten');

echo "== cleanup ==\n";
$r = req('POST', '/_mock/reset', null, $adminToken);
check($r['status'] === 200, 'reset akhir');

if ($failures !== []) {
    echo "\nGAGAL: " . count($failures) . " asersi.\n";
    foreach ($failures as $f) {
        echo "  - {$f}\n";
    }
    exit(1);
}
echo "\nSemua smoke test lolos.\n";