<?php
/**
 * Mock API KopiKita — VERSI LOKAL (perbaikan bug)
 * ------------------------------------------------------------------
 * File ini TIDAK di-commit ke git (lihat .git/info/exclude).
 *
 * Jalankan:
 *   php -S 127.0.0.1:4010 mock-api/server.local.php
 *
 * State terpisah dari mock-api/state.json, disimpan di:
 *   mock-api/state.local.json   (auto-dibuat, juga di-ignore git)
 *

 * Tombol darurat (kalau demo di luar jam 07.00–17.00 WIB):
 *   - set env MOCK_IGNORE_HOURS=1 sebelum start server, atau
 *   - kirim header X-Mock-Open-Outlet: 1 pada request.
 *
 * Reset data ke kondisi awal:
 *   POST /api/v1/_mock/reset
 */

declare(strict_types=1);

date_default_timezone_set('Asia/Jakarta');

// Jangan pernah tampilkan warning/notice sebagai HTML; response harus selalu JSON.
error_reporting(E_ALL);
ini_set('display_errors', '0');
ini_set('log_errors', '1');

header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, PUT, PATCH, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Authorization, Accept, X-Mock-Scenario, X-Mock-Open-Outlet');
header('Access-Control-Max-Age: 86400');
header('Content-Type: application/json; charset=utf-8');
header('X-Mock-Server: local-fixed');

if (($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'OPTIONS') {
    http_response_code(204);
    exit;
}

// ---------------------------------------------------------------------------
// Konstanta
// ---------------------------------------------------------------------------

const STATE_FILE = __DIR__ . '/state.local.json';

const STATUS_MENUNGGU = 'MENUNGGU';
const STATUS_DIPROSES = 'DIPROSES';
const STATUS_SIAP_DIAMBIL = 'SIAP_DIAMBIL';
const STATUS_SELESAI = 'SELESAI';
const STATUS_DIBATALKAN = 'DIBATALKAN';

const ORDER_STATUSES = [
    STATUS_MENUNGGU,
    STATUS_DIPROSES,
    STATUS_SIAP_DIAMBIL,
    STATUS_SELESAI,
    STATUS_DIBATALKAN,
];

const ACTIVE_STATUSES = [STATUS_MENUNGGU, STATUS_DIPROSES, STATUS_SIAP_DIAMBIL];
const HISTORY_STATUSES = [STATUS_SELESAI, STATUS_DIBATALKAN];

/** Transisi status yang diizinkan (sama dengan aturan di server.php). */
const ALLOWED_TRANSITIONS = [
    STATUS_MENUNGGU    => [STATUS_DIPROSES, STATUS_DIBATALKAN],
    STATUS_DIPROSES    => [STATUS_SIAP_DIAMBIL],
    STATUS_SIAP_DIAMBIL => [STATUS_SELESAI],
    STATUS_SELESAI     => [],
    STATUS_DIBATALKAN  => [],
];

const MAX_QTY_PER_MENU = 5;
const PICKUP_CODE_CHARS = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

// ---------------------------------------------------------------------------
// Handler error: semua warning/exception jadi JSON 500, bukan HTML
// ---------------------------------------------------------------------------

set_error_handler(static function (int $errno, string $errstr, string $errfile, int $errline): bool {
    if ((error_reporting() & $errno) === 0) {
        return false;
    }
    throw new ErrorException($errstr, 0, $errno, $errfile, $errline);
});

set_exception_handler(static function (Throwable $e): void {
    error_log(sprintf('[mock-api.local] %s @ %s:%d', $e->getMessage(), $e->getFile(), $e->getLine()));
    if (!headers_sent()) {
        http_response_code(500);
    }
    echo json_encode([
        'success' => false,
        'error' => [
            'code' => 'INTERNAL_ERROR',
            'message' => 'Terjadi kesalahan pada mock server. Detail ada di log terminal.',
        ],
    ], JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
    exit;
});

// ---------------------------------------------------------------------------
// Response helpers
// ---------------------------------------------------------------------------

function serverTime(): string
{
    return date('c');
}

function respondSuccess(mixed $data, string $message = 'OK', int $status = 200): never
{
    http_response_code($status);
    echo json_encode([
        'success' => true,
        'message' => $message,
        'meta' => ['server_time' => serverTime()],
        'data' => $data,
    ], JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
    exit;
}

function respondError(string $code, string $message, int $status = 422, array $details = []): never
{
    http_response_code($status);
    $error = ['code' => $code, 'message' => $message];
    if ($details !== []) {
        $error['details'] = $details;
    }
    echo json_encode([
        'success' => false,
        'error' => $error,
    ], JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
    exit;
}

// ---------------------------------------------------------------------------
// Helper request
// ---------------------------------------------------------------------------

/** Ambil query string dengan aman (array injection tidak bikin 500). */
function queryString(string $key, string $default = ''): string
{
    $value = $_GET[$key] ?? $default;
    return is_scalar($value) ? trim((string) $value) : $default;
}

/** Ambil query int; null kalau tidak dikirim / bukan angka positif. */
function queryInt(string $key): ?int
{
    $raw = queryString($key);
    if ($raw === '' || !preg_match('/^\d+$/', $raw)) {
        return null;
    }
    return (int) $raw;
}

function readJsonBody(): array
{
    $raw = file_get_contents('php://input');
    if ($raw === false || trim($raw) === '') {
        return [];
    }
    $decoded = json_decode($raw, true);
    if (json_last_error() !== JSON_ERROR_NONE) {
        respondError('INVALID_JSON', 'Body request bukan JSON yang valid.', 400, [
            'json_error' => json_last_error_msg(),
        ]);
    }
    if (!is_array($decoded)) {
        respondError('INVALID_JSON', 'Body request harus berupa objek JSON.', 400);
    }
    return $decoded;
}

function limitText(?string $text, int $max = 255): ?string
{
    if ($text === null) {
        return null;
    }
    $text = trim($text);
    if ($text === '') {
        return null;
    }
    return function_exists('mb_substr') ? mb_substr($text, 0, $max) : substr($text, 0, $max);
}

// ---------------------------------------------------------------------------
// State
// ---------------------------------------------------------------------------

function initialState(): array
{
    return [
        'outlets' => [
            ['id' => 1, 'code' => 'OUT-01', 'name' => 'KopiKita Sudirman Plaza', 'location_detail' => 'Lobby Utara, Gedung Sudirman Plaza', 'open_time' => '07:00:00', 'close_time' => '17:00:00'],
            ['id' => 2, 'code' => 'OUT-02', 'name' => 'KopiKita Kuningan Tower', 'location_detail' => 'Lt. 2 Food Promenade, Menara Kuningan', 'open_time' => '07:00:00', 'close_time' => '17:00:00'],
            ['id' => 3, 'code' => 'OUT-03', 'name' => 'KopiKita SCBD Hub', 'location_detail' => 'Lt. Mezzanine, Gedung SCBD Office Hub', 'open_time' => '07:00:00', 'close_time' => '17:00:00'],
        ],
        'categories' => [
            ['id' => 1, 'slug' => 'kopi-susu', 'name' => 'Kopi Susu', 'icon' => 'coffee', 'sort_order' => 1],
            ['id' => 2, 'slug' => 'kopi-klasik', 'name' => 'Kopi Klasik', 'icon' => 'coffee', 'sort_order' => 2],
            ['id' => 3, 'slug' => 'non-kopi', 'name' => 'Non-Kopi', 'icon' => 'cup-soda', 'sort_order' => 3],
            ['id' => 4, 'slug' => 'roti-camilan', 'name' => 'Roti & Camilan', 'icon' => 'croissant', 'sort_order' => 4],
        ],
        'menus' => [
            ['id' => 1, 'category_id' => 1, 'code' => 'MN-01', 'name' => 'Es Kopi Susu Gula Aren', 'description' => 'Espresso house blend, susu segar, dan gula aren organik.', 'image_url' => 'https://placehold.co/400x300?text=Es+Kopi+Susu+Gula+Aren', 'base_price' => 22000],
            ['id' => 2, 'category_id' => 1, 'code' => 'MN-02', 'name' => 'Kopi Susu Pandan', 'description' => 'Kopi susu creamy dengan sirup ekstrak pandan alami.', 'image_url' => 'https://placehold.co/400x300?text=Kopi+Susu+Pandan', 'base_price' => 24000],
            ['id' => 3, 'category_id' => 1, 'code' => 'MN-03', 'name' => 'Kopi Susu Hazelnut', 'description' => 'Perpaduan espresso, susu full cream, dan aroma hazelnut panggang.', 'image_url' => 'https://placehold.co/400x300?text=Kopi+Susu+Hazelnut', 'base_price' => 25000],
            ['id' => 4, 'category_id' => 2, 'code' => 'MN-04', 'name' => 'Iced Americano', 'description' => 'Double shot espresso dengan air dingin yang menyegarkan.', 'image_url' => 'https://placehold.co/400x300?text=Iced+Americano', 'base_price' => 18000],
            ['id' => 5, 'category_id' => 2, 'code' => 'MN-05', 'name' => 'Hot Cappuccino', 'description' => 'Espresso seimbang dengan steamed milk dan microfoam lembut.', 'image_url' => 'https://placehold.co/400x300?text=Hot+Cappuccino', 'base_price' => 23000],
            ['id' => 6, 'category_id' => 2, 'code' => 'MN-06', 'name' => 'Iced Cafe Latte', 'description' => 'Double shot espresso dengan susu segar dingin tanpa pemanis.', 'image_url' => 'https://placehold.co/400x300?text=Iced+Cafe+Latte', 'base_price' => 24000],
            ['id' => 7, 'category_id' => 3, 'code' => 'MN-07', 'name' => 'Iced Matcha Latte', 'description' => 'Bubuk matcha premium Uji dicampur susu segar dingin.', 'image_url' => 'https://placehold.co/400x300?text=Iced+Matcha+Latte', 'base_price' => 26000],
            ['id' => 8, 'category_id' => 3, 'code' => 'MN-08', 'name' => 'Dark Chocolate Iced', 'description' => 'Cokelat hitam pekat disajikan dingin dengan susu creamy.', 'image_url' => 'https://placehold.co/400x300?text=Dark+Chocolate+Iced', 'base_price' => 24000],
            ['id' => 9, 'category_id' => 3, 'code' => 'MN-09', 'name' => 'Lychee Iced Tea', 'description' => 'Teh hitam seduh dingin dengan sirup dan buah leci utuh.', 'image_url' => 'https://placehold.co/400x300?text=Lychee+Iced+Tea', 'base_price' => 20000],
            ['id' => 10, 'category_id' => 4, 'code' => 'MN-10', 'name' => 'Butter Croissant', 'description' => 'Pastry renyah berlapis dengan mentega Prancis panggang hangat.', 'image_url' => 'https://placehold.co/400x300?text=Butter+Croissant', 'base_price' => 22000],
            ['id' => 11, 'category_id' => 4, 'code' => 'MN-11', 'name' => 'Chocolate Danish', 'description' => 'Pastry manis berlapis isi dark chocolate stick.', 'image_url' => 'https://placehold.co/400x300?text=Chocolate+Danish', 'base_price' => 24000],
            ['id' => 12, 'category_id' => 4, 'code' => 'MN-12', 'name' => 'Smoked Beef & Cheese Sandwich', 'description' => 'Roti panggang isi daging asap, keju cheddar, dan saus mayo.', 'image_url' => 'https://placehold.co/400x300?text=Smoked+Beef+Sandwich', 'base_price' => 28000],
        ],
        'unavailable' => [
            '1_10' => true, // Butter Croissant habis di OUT-01
            '2_7' => true,  // Iced Matcha Latte habis di OUT-02
        ],
        'orders' => [
            [
                'id' => 101,
                'outlet_id' => 1,
                'outlet' => ['id' => 1, 'code' => 'OUT-01', 'name' => 'KopiKita Sudirman Plaza'],
                'pickup_code' => 'K7P9M2',
                'pickup_date' => date('Y-m-d'),
                'status' => STATUS_MENUNGGU,
                'total_amount' => 44000,
                'customer_note' => 'Es sedikit saja',
                'created_at' => date('c'),
                'customer' => ['id' => 1, 'name' => 'Budi Santoso', 'phone_number' => '081234567890'],
                'items' => [
                    ['menu_id' => 1, 'menu_name_snapshot' => 'Es Kopi Susu Gula Aren', 'unit_price_snapshot' => 22000, 'quantity' => 2, 'subtotal' => 44000],
                ],
            ],
        ],
    ];
}

function saveState(array $state): void
{
    $json = json_encode($state, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
    if ($json === false) {
        throw new RuntimeException('Gagal encode state: ' . json_last_error_msg());
    }

    // Tulis ke file sementara lalu rename -> tidak pernah ada file setengah jadi.
    $tmp = STATE_FILE . '.tmp';
    if (file_put_contents($tmp, $json, LOCK_EX) === false) {
        throw new RuntimeException('Gagal menulis ' . $tmp . ' (cek permission folder mock-api).');
    }
    if (!rename($tmp, STATE_FILE)) {
        throw new RuntimeException('Gagal memindahkan state sementara ke ' . STATE_FILE);
    }
}

function loadState(): array
{
    if (!file_exists(STATE_FILE)) {
        $state = initialState();
        saveState($state);
        return $state;
    }

    $raw = file_get_contents(STATE_FILE);
    $decoded = ($raw === false) ? null : json_decode($raw, true);

    // File korup / kosong -> bangun ulang, jangan bikin seluruh server 500.
    if (!is_array($decoded) || !isset($decoded['outlets'], $decoded['menus'], $decoded['orders'])) {
        error_log('[mock-api.local] state.local.json rusak, dibuat ulang.');
        $state = initialState();
        saveState($state);
        return $state;
    }

    foreach (['outlets', 'categories', 'menus', 'orders', 'unavailable'] as $key) {
        if (!isset($decoded[$key]) || !is_array($decoded[$key])) {
            $decoded[$key] = [];
        }
    }

    return $decoded;
}

// ---------------------------------------------------------------------------
// Helper domain
// ---------------------------------------------------------------------------

function findOutlet(array $state, int $outletId): ?array
{
    foreach ($state['outlets'] as $outlet) {
        if ((int) $outlet['id'] === $outletId) {
            return $outlet;
        }
    }
    return null;
}

function findMenu(array $state, int $menuId): ?array
{
    foreach ($state['menus'] as $menu) {
        if ((int) $menu['id'] === $menuId) {
            return $menu;
        }
    }
    return null;
}

function findCategory(array $state, int $categoryId): ?array
{
    foreach ($state['categories'] as $category) {
        if ((int) $category['id'] === $categoryId) {
            return $category;
        }
    }
    return null;
}

function findOrderIndex(array $state, int $orderId): ?int
{
    foreach ($state['orders'] as $index => $order) {
        if ((int) $order['id'] === $orderId) {
            return $index;
        }
    }
    return null;
}

/** Hitung is_open_now dari jam operasional (mendukung jam lintas tengah malam). */
function isOutletOpenNow(array $outlet): bool
{
    $open = (string) ($outlet['open_time'] ?? '00:00:00');
    $close = (string) ($outlet['close_time'] ?? '23:59:59');
    $now = date('H:i:s');

    if ($open <= $close) {
        return $now >= $open && $now <= $close;
    }
    return $now >= $open || $now <= $close;
}

function decorateOutlet(array $outlet): array
{
    $outlet['is_open_now'] = isOutletOpenNow($outlet);
    return $outlet;
}

function hoursCheckDisabled(): bool
{
    if (($_SERVER['HTTP_X_MOCK_OPEN_OUTLET'] ?? '') === '1') {
        return true;
    }
    return getenv('MOCK_IGNORE_HOURS') === '1';
}

function outletClosedError(array $outlet): never
{
    respondError('OUTLET_CLOSED', 'Outlet tutup. Pemesanan hanya diterima pukul 07.00–17.00 WIB.', 422, [
        'server_time' => serverTime(),
        'open_time' => $outlet['open_time'] ?? '07:00:00',
        'close_time' => $outlet['close_time'] ?? '17:00:00',
    ]);
}

function nextOrderId(array $state): int
{
    $max = 100;
    foreach ($state['orders'] as $order) {
        $max = max($max, (int) $order['id']);
    }
    return $max + 1;
}

/** pickup_code unik per pickup_date (sesuai unique index di migration orders). */
function generatePickupCode(array $state, string $pickupDate): string
{
    $length = strlen(PICKUP_CODE_CHARS) - 1;

    for ($attempt = 0; $attempt < 100; $attempt++) {
        $code = '';
        for ($i = 0; $i < 6; $i++) {
            $code .= PICKUP_CODE_CHARS[random_int(0, $length)];
        }

        $duplicate = false;
        foreach ($state['orders'] as $order) {
            if (($order['pickup_date'] ?? '') === $pickupDate && ($order['pickup_code'] ?? '') === $code) {
                $duplicate = true;
                break;
            }
        }
        if (!$duplicate) {
            return $code;
        }
    }

    throw new RuntimeException('Gagal membuat pickup_code unik setelah 100 percobaan.');
}

/** Ambil user dari header Authorization (fallback: customer default). */
function currentUser(): array
{
    $authorization = (string) ($_SERVER['HTTP_AUTHORIZATION'] ?? '');
    $token = strtolower(trim((string) preg_replace('/^Bearer\s+/i', '', $authorization)));

    if ($token === '') {
        // Perilaku lama dipertahankan: tanpa token tetap mengembalikan customer.
        return ['id' => 1, 'name' => 'Budi Santoso', 'email' => 'customer1@kopikita.test', 'phone_number' => '081234567890', 'role' => 'customer', 'outlet_id' => null];
    }
    if (str_contains($token, 'admin')) {
        return ['id' => 4, 'name' => 'Admin KopiKita', 'email' => 'admin@kopikita.test', 'phone_number' => null, 'role' => 'admin', 'outlet_id' => null];
    }
    if (str_contains($token, 'barista') && (str_contains($token, '_2') || str_contains($token, 'kuningan'))) {
        return ['id' => 3, 'name' => 'Barista Kuningan', 'email' => 'barista.kuningan@kopikita.test', 'phone_number' => null, 'role' => 'barista', 'outlet_id' => 2];
    }
    if (str_contains($token, 'barista')) {
        return ['id' => 2, 'name' => 'Barista Sudirman', 'email' => 'barista.sudirman@kopikita.test', 'phone_number' => null, 'role' => 'barista', 'outlet_id' => 1];
    }
    return ['id' => 1, 'name' => 'Budi Santoso', 'email' => 'customer1@kopikita.test', 'phone_number' => '081234567890', 'role' => 'customer', 'outlet_id' => null];
}

// ---------------------------------------------------------------------------
// Request dasar
// ---------------------------------------------------------------------------

$method = strtoupper((string) ($_SERVER['REQUEST_METHOD'] ?? 'GET'));
$path = (string) (parse_url((string) ($_SERVER['REQUEST_URI'] ?? '/'), PHP_URL_PATH) ?? '/');
$path = rtrim($path, '/');
if ($path === '') {
    $path = '/';
}

$body = readJsonBody();
$scenario = (string) ($_SERVER['HTTP_X_MOCK_SCENARIO'] ?? '');

// ---------------------------------------------------------------------------
// Simulasi skenario error via header X-Mock-Scenario
// ---------------------------------------------------------------------------

switch ($scenario) {
    case 'OUTLET_CLOSED':
        respondError('OUTLET_CLOSED', 'Outlet tutup. Pemesanan hanya diterima pukul 07.00–17.00 WIB.', 422, [
            'server_time' => serverTime(),
            'open_time' => '07:00:00',
            'close_time' => '17:00:00',
        ]);
    case 'MENU_UNAVAILABLE':
        respondError('MENU_UNAVAILABLE', 'Sebagian menu pada pesanan Anda sedang habis di outlet ini.', 422, [
            'unavailable_menus' => [['menu_id' => 10, 'name' => 'Butter Croissant']],
        ]);
    case 'MAX_QUANTITY_EXCEEDED':
        respondError('MAX_QUANTITY_EXCEEDED', 'Maksimal 5 porsi per menu dalam satu pesanan.', 422, [
            'violations' => [['menu_id' => 1, 'requested_quantity' => 6, 'max_allowed' => MAX_QTY_PER_MENU]],
        ]);
    case 'ORDER_CANNOT_BE_CANCELLED':
        respondError('ORDER_CANNOT_BE_CANCELLED', 'Pesanan sudah DIPROSES oleh barista dan tidak dapat dibatalkan.', 422, [
            'current_status' => STATUS_DIPROSES,
            'allowed_status_for_cancel' => STATUS_MENUNGGU,
        ]);
    case 'INVALID_STATUS_TRANSITION':
        respondError('INVALID_STATUS_TRANSITION', 'Transisi status tidak diizinkan.', 422);
}

// ---------------------------------------------------------------------------
// State
// ---------------------------------------------------------------------------

$state = loadState();

// ---------------------------------------------------------------------------
// 0. Utilitas lokal
// ---------------------------------------------------------------------------

if ($method === 'POST' && $path === '/api/v1/_mock/reset') {
    $state = initialState();
    saveState($state);
    respondSuccess([
        'outlets' => count($state['outlets']),
        'categories' => count($state['categories']),
        'menus' => count($state['menus']),
        'orders' => count($state['orders']),
    ], 'State mock berhasil di-reset ke kondisi awal');
}

// ---------------------------------------------------------------------------
// 1. Auth
// ---------------------------------------------------------------------------

if ($method === 'POST' && $path === '/api/v1/auth/register') {
    $name = trim((string) ($body['name'] ?? ''));
    $email = trim((string) ($body['email'] ?? ''));
    $phone = preg_replace('/[\s\-]/', '', trim((string) ($body['phone_number'] ?? ''))) ?? '';
    $password = (string) ($body['password'] ?? '');

    $fields = [];
    if ($name === '') {
        $fields['name'] = 'Nama wajib diisi.';
    }
    if ($email === '' || filter_var($email, FILTER_VALIDATE_EMAIL) === false) {
        $fields['email'] = 'Email wajib diisi dengan format yang valid.';
    }
    if ($phone === '' || preg_match('/^(\+62|62|0)[0-9]{8,13}$/', $phone) !== 1) {
        $fields['phone_number'] = 'Nomor HP wajib diisi (contoh: 081234567890).';
    }
    if ($password !== '' && strlen($password) < 6) {
        $fields['password'] = 'Password minimal 6 karakter.';
    }
    if ($fields !== []) {
        respondError('VALIDATION_ERROR', 'Data registrasi belum lengkap atau tidak valid.', 422, [
            'fields' => $fields,
        ]);
    }

    respondSuccess([
        'token' => 'mock_token_customer_' . random_int(100, 999),
        'user' => [
            'id' => 1,
            'name' => $name,
            'email' => $email,
            'phone_number' => $phone,
            'role' => 'customer',
            'outlet_id' => null,
        ],
    ], 'Registrasi berhasil', 201);
}

if ($method === 'POST' && $path === '/api/v1/auth/login') {
    $email = trim((string) ($body['email'] ?? ''));
    if ($email === '') {
        $email = 'customer1@kopikita.test';
    }

    $user = ['id' => 1, 'name' => 'Budi Santoso', 'email' => $email, 'phone_number' => '081234567890', 'role' => 'customer', 'outlet_id' => null];
    $token = 'mock_sanctum_token_customer';

    if (str_contains($email, 'barista.kuningan')) {
        $user = ['id' => 3, 'name' => 'Barista Kuningan', 'email' => $email, 'phone_number' => null, 'role' => 'barista', 'outlet_id' => 2];
        $token = 'mock_sanctum_token_barista_2';
    } elseif (str_contains($email, 'barista')) {
        $user = ['id' => 2, 'name' => 'Barista Sudirman', 'email' => $email, 'phone_number' => null, 'role' => 'barista', 'outlet_id' => 1];
        $token = 'mock_sanctum_token_barista';
    } elseif (str_contains($email, 'admin')) {
        $user = ['id' => 4, 'name' => 'Admin KopiKita', 'email' => $email, 'phone_number' => null, 'role' => 'admin', 'outlet_id' => null];
        $token = 'mock_sanctum_token_admin';
    }

    respondSuccess(['token' => $token, 'user' => $user], 'Login berhasil');
}

if ($method === 'POST' && $path === '/api/v1/auth/logout') {
    respondSuccess(null, 'Logout berhasil');
}

if ($method === 'GET' && $path === '/api/v1/auth/me') {
    respondSuccess(currentUser(), 'Profil pengguna berhasil dimuat');
}

// ---------------------------------------------------------------------------
// 2. Katalog
// ---------------------------------------------------------------------------

if ($method === 'GET' && $path === '/api/v1/outlets') {
    $outlets = array_map('decorateOutlet', $state['outlets']);
    respondSuccess(array_values($outlets), 'Daftar outlet berhasil dimuat');
}

if ($method === 'GET' && $path === '/api/v1/categories') {
    $categories = $state['categories'];
    usort($categories, static fn(array $a, array $b): int => ((int) $a['sort_order']) <=> ((int) $b['sort_order']));
    respondSuccess(array_values($categories), 'Daftar kategori berhasil dimuat');
}

if ($method === 'GET' && preg_match('#^/api/v1/outlets/(\d+)/menus$#', $path, $matches) === 1) {
    $outletId = (int) $matches[1];
    $outlet = findOutlet($state, $outletId);
    if ($outlet === null) {
        respondError('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan', 404);
    }

    $categoryIdFilter = queryInt('category_id');
    $searchFilter = strtolower(queryString('search'));

    $menus = [];
    foreach ($state['menus'] as $menu) {
        if ($categoryIdFilter !== null && (int) $menu['category_id'] !== $categoryIdFilter) {
            continue;
        }
        if ($searchFilter !== '' && !str_contains(strtolower((string) $menu['name']), $searchFilter)) {
            continue;
        }

        $category = findCategory($state, (int) $menu['category_id']);

        $menus[] = [
            'id' => (int) $menu['id'],
            'code' => $menu['code'],
            'name' => $menu['name'],
            'description' => $menu['description'] ?? null,
            'image_url' => $menu['image_url'] ?? null,
            'base_price' => (int) $menu['base_price'],
            'is_available' => !isset($state['unavailable']["{$outletId}_{$menu['id']}"]),
            'category' => $category,
        ];
    }

    respondSuccess([
        'outlet' => decorateOutlet($outlet),
        'menus' => $menus,
    ], 'Katalog menu outlet berhasil dimuat');
}

// ---------------------------------------------------------------------------
// 3. Pesanan pelanggan
// ---------------------------------------------------------------------------

if ($method === 'GET' && $path === '/api/v1/orders') {
    $scope = queryString('scope');
    $orders = $state['orders'];

    if ($scope === 'active') {
        $orders = array_values(array_filter($orders, static fn(array $o): bool => in_array($o['status'], ACTIVE_STATUSES, true)));
    } elseif ($scope === 'history') {
        $orders = array_values(array_filter($orders, static fn(array $o): bool => in_array($o['status'], HISTORY_STATUSES, true)));
    }

    respondSuccess(array_values($orders), 'Daftar pesanan dimuat');
}

if ($method === 'POST' && $path === '/api/v1/orders') {
    // --- outlet ---
    $rawOutletId = $body['outlet_id'] ?? null;
    if (!is_numeric($rawOutletId)) {
        respondError('VALIDATION_ERROR', 'outlet_id wajib diisi.', 422, [
            'fields' => ['outlet_id' => 'outlet_id wajib berupa angka.'],
        ]);
    }
    $outletId = (int) $rawOutletId;
    $outlet = findOutlet($state, $outletId);
    if ($outlet === null) {
        respondError('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan', 404);
    }

    // --- jam operasional ---
    if (!hoursCheckDisabled() && !isOutletOpenNow($outlet)) {
        outletClosedError($outlet);
    }

    // --- items ---
    $rawItems = $body['items'] ?? null;
    if (!is_array($rawItems) || $rawItems === []) {
        respondError('VALIDATION_ERROR', 'Pesanan minimal berisi 1 menu.', 422, [
            'fields' => ['items' => 'items wajib berupa array dan tidak boleh kosong.'],
        ]);
    }

    $qtyByMenu = [];
    foreach ($rawItems as $index => $item) {
        if (!is_array($item)) {
            respondError('VALIDATION_ERROR', "items[{$index}] tidak valid.", 422);
        }

        $menuId = filter_var($item['menu_id'] ?? null, FILTER_VALIDATE_INT);
        if ($menuId === false || $menuId < 1) {
            respondError('VALIDATION_ERROR', "items[{$index}].menu_id tidak valid.", 422, [
                'fields' => ["items.{$index}.menu_id" => 'menu_id wajib berupa angka positif.'],
            ]);
        }

        $quantity = filter_var($item['quantity'] ?? null, FILTER_VALIDATE_INT);
        if ($quantity === false || $quantity < 1) {
            respondError('VALIDATION_ERROR', "items[{$index}].quantity minimal 1.", 422, [
                'fields' => ["items.{$index}.quantity" => 'quantity wajib berupa angka minimal 1.'],
            ]);
        }

        // menu harus ada di katalog
        if (findMenu($state, (int) $menuId) === null) {
            respondError('VALIDATION_ERROR', "Menu dengan id {$menuId} tidak ditemukan.", 422, [
                'fields' => ["items.{$index}.menu_id" => 'menu_id tidak terdaftar pada katalog.'],
            ]);
        }

        $qtyByMenu[(int) $menuId] = ($qtyByMenu[(int) $menuId] ?? 0) + (int) $quantity;
    }

    // --- batas qty + ketersediaan + snapshot harga ---
    $orderItems = [];
    $totalAmount = 0;

    foreach ($qtyByMenu as $menuId => $quantity) {
        if ($quantity > MAX_QTY_PER_MENU) {
            respondError('MAX_QUANTITY_EXCEEDED', 'Maksimal 5 porsi per menu dalam satu pesanan.', 422, [
                'violations' => [[
                    'menu_id' => $menuId,
                    'requested_quantity' => $quantity,
                    'max_allowed' => MAX_QTY_PER_MENU,
                ]],
            ]);
        }

        if (isset($state['unavailable']["{$outletId}_{$menuId}"])) {
            $menu = findMenu($state, (int) $menuId);
            respondError('MENU_UNAVAILABLE', 'Sebagian menu pada pesanan Anda sedang habis di outlet ini.', 422, [
                'unavailable_menus' => [['menu_id' => $menuId, 'name' => $menu['name'] ?? 'Menu']],
            ]);
        }

        $menu = findMenu($state, (int) $menuId);
        $unitPrice = (int) $menu['base_price'];
        $subtotal = $unitPrice * $quantity;
        $totalAmount += $subtotal;

        $orderItems[] = [
            'menu_id' => (int) $menuId,
            'menu_name_snapshot' => $menu['name'],
            'unit_price_snapshot' => $unitPrice,
            'quantity' => $quantity,
            'subtotal' => $subtotal,
        ];
    }

    // --- susun order ---
    $pickupDate = date('Y-m-d');
    $pickupCode = generatePickupCode($state, $pickupDate);

    $newOrder = [
        'id' => nextOrderId($state),
        'outlet_id' => $outletId,
        'outlet' => ['id' => (int) $outlet['id'], 'code' => $outlet['code'], 'name' => $outlet['name']],
        'pickup_code' => $pickupCode,
        'pickup_date' => $pickupDate,
        'status' => STATUS_MENUNGGU,
        'total_amount' => $totalAmount,
        'customer_note' => limitText(isset($body['customer_note']) ? (string) $body['customer_note'] : null),
        'created_at' => serverTime(),
        'customer' => ['id' => 1, 'name' => 'Budi Santoso', 'phone_number' => '081234567890'],
        'items' => $orderItems,
    ];

    $state['orders'][] = $newOrder;
    saveState($state);

    respondSuccess($newOrder, 'Pesanan berhasil dibuat', 201);
}

if ($method === 'GET' && preg_match('#^/api/v1/orders/(\d+)$#', $path, $matches) === 1) {
    $index = findOrderIndex($state, (int) $matches[1]);
    if ($index === null) {
        respondError('RESOURCE_NOT_FOUND', 'Pesanan tidak ditemukan', 404);
    }
    respondSuccess($state['orders'][$index], 'Detail pesanan dimuat');
}

if ($method === 'POST' && preg_match('#^/api/v1/orders/(\d+)/cancel$#', $path, $matches) === 1) {
    $index = findOrderIndex($state, (int) $matches[1]);
    if ($index === null) {
        respondError('RESOURCE_NOT_FOUND', 'Pesanan tidak ditemukan', 404);
    }

    $order = $state['orders'][$index];
    if ($order['status'] !== STATUS_MENUNGGU) {
        respondError('ORDER_CANNOT_BE_CANCELLED', "Pesanan sudah {$order['status']} dan tidak dapat dibatalkan.", 422, [
            'current_status' => $order['status'],
            'allowed_status_for_cancel' => STATUS_MENUNGGU,
        ]);
    }

    // Kontrak backend: cancel_reason wajib, min 5 karakter.
    $cancelReason = trim((string) ($body['cancel_reason'] ?? ''));
    if (mb_strlen($cancelReason) < 5) {
        respondError('VALIDATION_ERROR', 'cancel_reason wajib diisi minimal 5 karakter.', 422, [
            'fields' => ['cancel_reason' => 'Alasan pembatalan wajib diisi minimal 5 karakter.'],
        ]);
    }

    $state['orders'][$index]['status'] = STATUS_DIBATALKAN;
    $state['orders'][$index]['cancel_reason'] = limitText($cancelReason);
    $state['orders'][$index]['cancelled_at'] = serverTime();
    saveState($state);

    respondSuccess($state['orders'][$index], 'Pesanan berhasil dibatalkan');
}

// ---------------------------------------------------------------------------
// 4. Operasional web barista / admin
// ---------------------------------------------------------------------------

if ($method === 'GET' && preg_match('#^/api/v1/admin/outlets/(\d+)/orders$#', $path, $matches) === 1) {
    $outletId = (int) $matches[1];
    if (findOutlet($state, $outletId) === null) {
        respondError('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan', 404);
    }

    // Kontrak backend: ?status= berisi daftar status dipisah koma, ?date=today|YYYY-MM-DD.
    $statusFilter = array_values(array_filter(array_map('trim', explode(',', strtoupper(queryString('status'))))));
    if ($statusFilter !== [] && array_diff($statusFilter, ORDER_STATUSES) !== []) {
        respondError('VALIDATION_ERROR', "Status '" . implode(',', $statusFilter) . "' tidak dikenal.", 422, [
            'allowed_statuses' => ORDER_STATUSES,
        ]);
    }
    $codeFilter = strtoupper(queryString('pickup_code'));
    $dateFilter = queryString('date');
    if ($dateFilter === 'today') {
        $dateFilter = date('Y-m-d');
    }

    $filtered = array_values(array_filter($state['orders'], static function (array $order) use ($outletId, $statusFilter, $codeFilter, $dateFilter): bool {
        if ((int) $order['outlet_id'] !== $outletId) {
            return false;
        }
        if ($statusFilter !== [] && !in_array($order['status'], $statusFilter, true)) {
            return false;
        }
        if ($codeFilter !== '' && !str_contains(strtoupper((string) $order['pickup_code']), $codeFilter)) {
            return false;
        }
        if ($dateFilter !== '' && ($order['pickup_date'] ?? '') !== $dateFilter) {
            return false;
        }
        return true;
    }));

    respondSuccess($filtered, 'Daftar antrean pesanan outlet berhasil dimuat');
}

if ($method === 'PATCH' && preg_match('#^/api/v1/admin/outlets/(\d+)/orders/(\d+)/status$#', $path, $matches) === 1) {
    $outletId = (int) $matches[1];
    $index = findOrderIndex($state, (int) $matches[2]);
    if ($index === null || (int) $state['orders'][$index]['outlet_id'] !== $outletId) {
        respondError('RESOURCE_NOT_FOUND', 'Pesanan tidak ditemukan pada outlet ini.', 404);
    }

    $targetStatus = strtoupper(trim((string) ($body['status'] ?? '')));
    if ($targetStatus === '') {
        respondError('VALIDATION_ERROR', 'status wajib diisi.', 422, [
            'fields' => ['status' => 'Nilai status tidak boleh kosong.'],
        ]);
    }
    if (!in_array($targetStatus, ORDER_STATUSES, true)) {
        respondError('VALIDATION_ERROR', "Status '{$targetStatus}' tidak dikenal.", 422, [
            'allowed_statuses' => ORDER_STATUSES,
        ]);
    }

    $currentStatus = $state['orders'][$index]['status'];
    if (!in_array($targetStatus, ALLOWED_TRANSITIONS[$currentStatus] ?? [], true)) {
        respondError('INVALID_STATUS_TRANSITION', "Transisi status dari {$currentStatus} ke {$targetStatus} tidak diizinkan.", 422, [
            'current_status' => $currentStatus,
            'allowed_next_statuses' => ALLOWED_TRANSITIONS[$currentStatus] ?? [],
        ]);
    }

    // Kontrak backend: DIBATALKAN wajib cancel_reason (min 5 karakter), bukan diisi otomatis.
    $cancelReason = trim((string) ($body['cancel_reason'] ?? ''));
    if ($targetStatus === STATUS_DIBATALKAN && mb_strlen($cancelReason) < 5) {
        respondError('VALIDATION_ERROR', 'cancel_reason wajib diisi minimal 5 karakter.', 422, [
            'fields' => ['cancel_reason' => 'Alasan pembatalan wajib diisi minimal 5 karakter.'],
        ]);
    }

    $state['orders'][$index]['status'] = $targetStatus;
    $state['orders'][$index]['updated_at'] = serverTime();

    if ($targetStatus === STATUS_DIBATALKAN) {
        $state['orders'][$index]['cancel_reason'] = limitText($cancelReason);
        $state['orders'][$index]['cancelled_at'] = serverTime();
    }

    saveState($state);

    respondSuccess([
        'id' => (int) $state['orders'][$index]['id'],
        'pickup_code' => $state['orders'][$index]['pickup_code'],
        'previous_status' => $currentStatus,
        'status' => $targetStatus,
    ], "Status pesanan diperbarui ke {$targetStatus}");
}

if ($method === 'PATCH' && preg_match('#^/api/v1/admin/outlets/(\d+)/menus/(\d+)/availability$#', $path, $matches) === 1) {
    $outletId = (int) $matches[1];
    $menuId = (int) $matches[2];

    if (findOutlet($state, $outletId) === null) {
        respondError('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan', 404);
    }
    $menu = findMenu($state, $menuId);
    if ($menu === null) {
        respondError('RESOURCE_NOT_FOUND', 'Menu tidak ditemukan', 404);
    }

    // Catatan: filter_var(null, FILTER_VALIDATE_BOOLEAN, FILTER_NULL_ON_FAILURE) mengembalikan
    // false (bukan null), jadi keberadaan key harus dicek eksplisit lebih dulu.
    if (!array_key_exists('is_available', $body) || $body['is_available'] === null) {
        respondError('VALIDATION_ERROR', 'is_available wajib dikirim.', 422, [
            'fields' => ['is_available' => 'Gunakan true/false (atau 1/0).'],
        ]);
    }

    $flag = filter_var($body['is_available'], FILTER_VALIDATE_BOOLEAN, FILTER_NULL_ON_FAILURE);
    if ($flag === null) {
        respondError('VALIDATION_ERROR', 'is_available wajib bernilai true atau false.', 422, [
            'fields' => ['is_available' => 'Gunakan true/false (atau 1/0).'],
        ]);
    }

    $key = "{$outletId}_{$menuId}";
    if ($flag) {
        unset($state['unavailable'][$key]);
    } else {
        $state['unavailable'][$key] = true;
    }
    saveState($state);

    respondSuccess([
        'outlet_id' => $outletId,
        'menu_id' => $menuId,
        'menu_name' => $menu['name'],
        'is_available' => $flag,
    ], 'Ketersediaan menu diperbarui');
}

// ---------------------------------------------------------------------------

respondError('RESOURCE_NOT_FOUND', "Endpoint {$method} {$path} tidak ditemukan di Mock API.", 404);
