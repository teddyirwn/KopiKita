<?php
/**
 * Mock API KopiKita
 * ------------------------------------------------------------------
 * Kontrak: docs/API_SPECS.md (40 endpoint) + docs/openapi.yaml.
 * File ini DI-COMMIT ke git, bersama seed mock-api/state.json.
 *
 * Jalankan:
 *   php -S 127.0.0.1:4010 mock-api/server.php
 *
 * Seed (read-only) : mock-api/state.json
 * State kerja      : mock-api/state.local.json  (auto-dibuat, di-ignore git)
 *
 * Tombol darurat saat demo di luar jam operasional:
 *   - env MOCK_IGNORE_HOURS=1, atau
 *   - header X-Mock-Open-Outlet: 1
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
header('X-Mock-Server: contract-v2');

if (($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'OPTIONS') {
    http_response_code(204);
    exit;
}

// ---------------------------------------------------------------------------
// Konstanta
// ---------------------------------------------------------------------------

/** Naikkan saat bentuk state berubah: state.local.json lama otomatis dibangun ulang. */
const STATE_VERSION = 3;

const STATE_FILE = __DIR__ . '/state.local.json';
const SEED_FILE = __DIR__ . '/state.json';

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

/** Transisi status legal (BR-01), sama dengan backend OrderService. */
const ALLOWED_TRANSITIONS = [
    STATUS_MENUNGGU      => [STATUS_DIPROSES, STATUS_DIBATALKAN],
    STATUS_DIPROSES      => [STATUS_SIAP_DIAMBIL],
    STATUS_SIAP_DIAMBIL  => [STATUS_SELESAI],
    STATUS_SELESAI       => [],
    STATUS_DIBATALKAN    => [],
];

const MAX_QTY_PER_MENU = 5;
const MAX_ACTIVE_ORDERS = 3;
const PICKUP_CODE_CHARS = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
const PHONE_REGEX = '/^(\+62|62|0)8[1-9][0-9]{6,11}$/';
const DEFAULT_PER_PAGE = 15;
const MAX_PER_PAGE = 100;
const OTP_TTL_SECONDS = 600;
const OTP_MAX_ATTEMPTS = 5;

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
    error_log(sprintf('[mock-api] %s @ %s:%d', $e->getMessage(), $e->getFile(), $e->getLine()));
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
// Response helpers (envelope API_SPECS.md)
// ---------------------------------------------------------------------------

function serverTime(): string
{
    return date('c');
}

function respondSuccess(mixed $data, string $message = 'OK', int $status = 200, ?array $pagination = null): never
{
    http_response_code($status);
    $meta = ['server_time' => serverTime()];
    if ($pagination !== null) {
        $meta['pagination'] = $pagination;
    }
    echo json_encode([
        'success' => true,
        'message' => $message,
        'meta' => $meta,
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

/** VALIDATION_ERROR dengan peta per-field (details.fields). */
function failFields(array $fields, string $message = 'Data yang dikirim belum valid.'): never
{
    respondError('VALIDATION_ERROR', $message, 422, ['fields' => $fields]);
}

function respondTooManyRequests(int $retryAfter = 60): never
{
    header('Retry-After: ' . $retryAfter);
    respondError('TOO_MANY_REQUESTS', 'Terlalu banyak permintaan. Coba lagi dalam ' . $retryAfter . ' detik.', 429, [
        'retry_after_seconds' => $retryAfter,
    ]);
}

/** Potong daftar sesuai ?page & ?per_page, sekalian kirim meta.pagination. */
function respondPaginated(array $rows, string $message): never
{
    $page = max(1, queryInt('page') ?? 1);
    $perPage = queryInt('per_page') ?? DEFAULT_PER_PAGE;
    $perPage = $perPage < 1 ? DEFAULT_PER_PAGE : min($perPage, MAX_PER_PAGE);

    $total = count($rows);
    respondSuccess(
        array_slice(array_values($rows), ($page - 1) * $perPage, $perPage),
        $message,
        200,
        [
            'current_page' => $page,
            'per_page' => $perPage,
            'total' => $total,
            'last_page' => max(1, (int) ceil($total / $perPage)),
        ]
    );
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
    if (json_last_error() !== JSON_ERROR_NONE || !is_array($decoded)) {
        respondError('VALIDATION_ERROR', 'Body request harus berupa objek JSON yang valid.', 422);
    }
    return $decoded;
}

function textLength(string $text): int
{
    return function_exists('mb_strlen') ? mb_strlen($text) : strlen($text);
}

function normalizePhone(mixed $value): string
{
    return preg_replace('/[\s\-\.]/', '', trim((string) $value)) ?? '';
}

function isPhoneValid(string $phone): bool
{
    return preg_match(PHONE_REGEX, $phone) === 1;
}

function slugify(string $text): string
{
    $slug = preg_replace('/[^a-z0-9]+/', '-', strtolower(trim($text))) ?? '';
    return trim($slug, '-');
}

/** true/false dari JSON boolean atau 1/0/"true"/"false"; null kalau bukan boolean. */
function parseBool(mixed $value): ?bool
{
    if (is_bool($value)) {
        return $value;
    }
    if ($value === 1 || $value === '1' || $value === 'true') {
        return true;
    }
    if ($value === 0 || $value === '0' || $value === 'false') {
        return false;
    }
    return null;
}

function isDateString(string $value): bool
{
    if (!preg_match('/^(\d{4})-(\d{2})-(\d{2})$/', $value, $m)) {
        return false;
    }
    return checkdate((int) $m[2], (int) $m[3], (int) $m[1]);
}

function csvStatuses(string $raw): array
{
    return array_values(array_filter(array_map('trim', explode(',', strtoupper($raw))), static fn(string $v): bool => $v !== ''));
}

// ---------------------------------------------------------------------------
// State: seed dari state.json, kerja di state.local.json
// ---------------------------------------------------------------------------

/** Baca seed dan lengkapi data turunan (tanggal pickup aktif, pivot outlet_menus). */
function seedState(): array
{
    $raw = file_get_contents(SEED_FILE);
    $seed = ($raw === false) ? null : json_decode($raw, true);
    if (!is_array($seed)) {
        throw new RuntimeException('mock-api/state.json tidak ada / bukan JSON valid.');
    }

    $today = date('Y-m-d');
    foreach ($seed['orders'] as $index => $order) {
        if (in_array($order['status'], ACTIVE_STATUSES, true)) {
            // Seed statis tidak bisa menyimpan "hari ini"; order aktif selalu dijadwalkan hari ini.
            $seed['orders'][$index]['pickup_date'] = $today;
        }
    }

    $seed['outlet_menus'] = [];
    foreach ($seed['outlets'] as $outlet) {
        foreach ($seed['menus'] as $menu) {
            if (empty($outlet['deleted_at']) && empty($menu['deleted_at'])) {
                $seed['outlet_menus'][$outlet['id'] . '_' . $menu['id']] = true;
            }
        }
    }

    $seed['otp'] = [];
    $seed['device_tokens'] = [];
    $seed['version'] = STATE_VERSION;

    return $seed;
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
        $state = seedState();
        saveState($state);
        return $state;
    }

    $raw = file_get_contents(STATE_FILE);
    $decoded = ($raw === false) ? null : json_decode($raw, true);

    if (!is_array($decoded) || ($decoded['version'] ?? 0) !== STATE_VERSION) {
        error_log('[mock-api] state.local.json usang / rusak, dibuat ulang dari state.json.');
        $state = seedState();
        saveState($state);
        return $state;
    }

    foreach (['outlets', 'categories', 'menus', 'orders', 'users', 'otp', 'device_tokens', 'outlet_menus', 'unavailable'] as $key) {
        if (!isset($decoded[$key]) || !is_array($decoded[$key])) {
            $decoded[$key] = [];
        }
    }

    return $decoded;
}

// ---------------------------------------------------------------------------
// Helper domain
// ---------------------------------------------------------------------------

function indexOfId(array $rows, int $id): ?int
{
    foreach ($rows as $index => $row) {
        if ((int) ($row['id'] ?? 0) === $id) {
            return (int) $index;
        }
    }
    return null;
}

function nextId(array $rows, int $floor = 0): int
{
    $max = $floor;
    foreach ($rows as $row) {
        $max = max($max, (int) ($row['id'] ?? 0));
    }
    return $max + 1;
}

function findOutlet(array $state, int $outletId, bool $includeDeleted = false): ?array
{
    $index = indexOfId($state['outlets'], $outletId);
    if ($index === null) {
        return null;
    }
    $outlet = $state['outlets'][$index];
    if (!$includeDeleted && !empty($outlet['deleted_at'])) {
        return null;
    }
    return $outlet;
}

function findCategory(array $state, int $categoryId, bool $includeDeleted = false): ?array
{
    $index = indexOfId($state['categories'], $categoryId);
    if ($index === null) {
        return null;
    }
    $category = $state['categories'][$index];
    if (!$includeDeleted && !empty($category['deleted_at'])) {
        return null;
    }
    return $category;
}

function findMenu(array $state, int $menuId, bool $includeDeleted = false): ?array
{
    $index = indexOfId($state['menus'], $menuId);
    if ($index === null) {
        return null;
    }
    $menu = $state['menus'][$index];
    if (!$includeDeleted && !empty($menu['deleted_at'])) {
        return null;
    }
    return $menu;
}

function findUser(array $state, int $userId, bool $includeDeleted = false): ?array
{
    $index = indexOfId($state['users'], $userId);
    if ($index === null) {
        return null;
    }
    $user = $state['users'][$index];
    if (!$includeDeleted && !empty($user['deleted_at'])) {
        return null;
    }
    return $user;
}

function findUserIndexByEmail(array $state, string $email): ?int
{
    $needle = strtolower($email);
    foreach ($state['users'] as $index => $user) {
        if (strtolower((string) $user['email']) === $needle) {
            return (int) $index;
        }
    }
    return null;
}

function findOrderIndex(array $state, int $orderId): ?int
{
    return indexOfId($state['orders'], $orderId);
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

function hoursCheckDisabled(): bool
{
    if (($_SERVER['HTTP_X_MOCK_OPEN_OUTLET'] ?? '') === '1') {
        return true;
    }
    return getenv('MOCK_IGNORE_HOURS') === '1';
}

function outletClosedError(array $outlet): never
{
    respondError('OUTLET_CLOSED', 'Outlet tutup. Pemesanan hanya diterima pukul ' . substr((string) $outlet['open_time'], 0, 5) . '–' . substr((string) $outlet['close_time'], 0, 5) . ' WIB.', 422, [
        'server_time' => serverTime(),
        'open_time' => $outlet['open_time'] ?? '07:00:00',
        'close_time' => $outlet['close_time'] ?? '17:00:00',
    ]);
}

/** Menu baru otomatis terdaftar di semua outlet aktif (API_SPECS: Master Menu). */
function registerMenuForOutlets(array &$state, int $menuId): void
{
    foreach ($state['outlets'] as $outlet) {
        if (!empty($outlet['is_active']) && empty($outlet['deleted_at'])) {
            $state['outlet_menus'][$outlet['id'] . '_' . $menuId] = true;
        }
    }
}

/** Outlet baru otomatis mendapat entri outlet_menus untuk semua menu aktif. */
function registerOutletsForMenu(array &$state, int $outletId): void
{
    foreach ($state['menus'] as $menu) {
        if (empty($menu['deleted_at'])) {
            $state['outlet_menus'][$outletId . '_' . $menu['id']] = true;
        }
    }
}

function isMenuAvailableAtOutlet(array $state, int $outletId, int $menuId): bool
{
    $key = $outletId . '_' . $menuId;
    return isset($state['outlet_menus'][$key]) && !isset($state['unavailable'][$key]);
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

function nextItemId(array $state): int
{
    $max = 0;
    foreach ($state['orders'] as $order) {
        foreach ($order['items'] ?? [] as $item) {
            $max = max($max, (int) ($item['id'] ?? 0));
        }
    }
    return $max + 1;
}

function nextStatusLogId(array $state): int
{
    $max = 0;
    foreach ($state['orders'] as $order) {
        foreach ($order['status_logs'] ?? [] as $log) {
            $max = max($max, (int) ($log['id'] ?? 0));
        }
    }
    return $max + 1;
}

// ---------------------------------------------------------------------------
// Resource (bentuk data sesuai API_SPECS.md § Referensi)
// ---------------------------------------------------------------------------

function publicOutlet(array $outlet): array
{
    return [
        'id' => (int) $outlet['id'],
        'code' => $outlet['code'],
        'name' => $outlet['name'],
        'location_detail' => $outlet['location_detail'],
        'open_time' => $outlet['open_time'],
        'close_time' => $outlet['close_time'],
        'is_active' => isOutletOpenNow($outlet),
    ];
}

function adminOutletResource(array $outlet): array
{
    return [
        'id' => (int) $outlet['id'],
        'code' => $outlet['code'],
        'name' => $outlet['name'],
        'location_detail' => $outlet['location_detail'],
        'open_time' => $outlet['open_time'],
        'close_time' => $outlet['close_time'],
        'is_active' => (bool) ($outlet['is_active'] ?? true),
        'is_open_now' => isOutletOpenNow($outlet),
        'created_at' => $outlet['created_at'] ?? serverTime(),
    ];
}

function categoryResource(array $category): array
{
    return [
        'id' => (int) $category['id'],
        'slug' => $category['slug'],
        'name' => $category['name'],
        'icon' => $category['icon'] ?? null,
        'sort_order' => (int) ($category['sort_order'] ?? 0),
    ];
}

function menuResource(array $menu, ?array $category, bool $isAvailable = true): array
{
    return [
        'id' => (int) $menu['id'],
        'code' => $menu['code'],
        'name' => $menu['name'],
        'description' => $menu['description'] ?? null,
        'image_url' => $menu['image_url'] ?? null,
        'base_price' => (int) $menu['base_price'],
        'is_available' => $isAvailable,
        'category' => $category === null ? null : categoryResource($category),
    ];
}

function userResource(array $user): array
{
    return [
        'id' => (int) $user['id'],
        'name' => $user['name'],
        'email' => $user['email'],
        'phone_number' => $user['phone_number'] ?? null,
        'profile_photo_url' => $user['profile_photo_url'] ?? null,
        'role' => $user['role'],
        'outlet_id' => ($user['outlet_id'] ?? null) === null ? null : (int) $user['outlet_id'],
    ];
}

function adminUserResource(array $state, array $user): array
{
    $resource = userResource($user);
    $outlet = ($user['outlet_id'] ?? null) === null ? null : findOutlet($state, (int) $user['outlet_id'], true);

    $resource['is_active'] = (bool) ($user['is_active'] ?? true);
    $resource['outlet'] = $outlet === null ? null : [
        'id' => (int) $outlet['id'],
        'code' => $outlet['code'],
        'name' => $outlet['name'],
    ];
    $resource['created_at'] = $user['created_at'] ?? serverTime();

    return $resource;
}

function orderItemResource(array $item): array
{
    return [
        'id' => (int) $item['id'],
        'menu_id' => (int) $item['menu_id'],
        'menu_name' => $item['menu_name_snapshot'],
        'unit_price' => (int) $item['unit_price_snapshot'],
        'quantity' => (int) $item['quantity'],
        'subtotal' => (int) $item['subtotal'],
    ];
}

function orderResource(array $state, array $order, bool $withCustomer = false, bool $withStatusLogs = false): array
{
    $outlet = findOutlet($state, (int) $order['outlet_id'], true);

    $resource = [
        'id' => (int) $order['id'],
        'pickup_code' => $order['pickup_code'],
        'pickup_date' => $order['pickup_date'],
        'status' => $order['status'],
        'total_amount' => (int) $order['total_amount'],
        'customer_note' => $order['customer_note'] ?? null,
        'cancel_reason' => $order['cancel_reason'] ?? null,
        'cancelled_at' => $order['cancelled_at'] ?? null,
        'created_at' => $order['created_at'],
        'outlet' => $outlet === null ? null : publicOutlet($outlet),
    ];

    if ($withCustomer) {
        $customer = findUser($state, (int) $order['customer_id'], true);
        $resource['customer'] = $customer === null ? null : userResource($customer);
    }

    $resource['items'] = array_map('orderItemResource', $order['items'] ?? []);

    if ($withStatusLogs) {
        $resource['status_logs'] = array_map(static function (array $log) use ($state): array {
            $actor = findUser($state, (int) $log['changed_by'], true);
            return [
                'id' => (int) $log['id'],
                'from_status' => $log['from_status'],
                'to_status' => $log['to_status'],
                'changed_by' => $actor === null ? null : [
                    'id' => (int) $actor['id'],
                    'name' => $actor['name'],
                    'role' => $actor['role'],
                ],
                'changed_at' => $log['changed_at'],
            ];
        }, $order['status_logs'] ?? []);
    }

    return $resource;
}

// ---------------------------------------------------------------------------
// Auth & akses
// ---------------------------------------------------------------------------

function scenario(string $code): bool
{
    return (string) ($_SERVER['HTTP_X_MOCK_SCENARIO'] ?? '') === $code;
}

/** User dari Bearer token; null kalau token tidak dikirim. */
function currentUser(array $state): ?array
{
    $authorization = (string) ($_SERVER['HTTP_AUTHORIZATION'] ?? '');
    $token = trim((string) preg_replace('/^Bearer\s+/i', '', $authorization));

    if ($token === '') {
        return null;
    }

    foreach ($state['users'] as $user) {
        if (($user['token'] ?? null) === $token) {
            return $user;
        }
    }

    // Kenyamanan mock: token karangan tetap dipetakan ke akun seed.
    if (str_contains($token, 'admin')) {
        return findUser($state, 4);
    }
    if (str_contains($token, 'barista') && (str_contains($token, '_2') || str_contains($token, 'kuningan'))) {
        return findUser($state, 3);
    }
    if (str_contains($token, 'barista')) {
        return findUser($state, 2);
    }
    return findUser($state, 1);
}

function requireAuth(array $state): array
{
    $user = currentUser($state);
    if ($user === null) {
        respondError('UNAUTHENTICATED', 'Token tidak ada atau tidak valid.', 401);
    }
    if (empty($user['is_active'])) {
        respondError('ACCOUNT_INACTIVE', 'Akun dinonaktifkan.', 403);
    }
    return $user;
}

function requireRole(array $state, array $roles): array
{
    $user = requireAuth($state);
    if (!in_array($user['role'], $roles, true)) {
        respondError('FORBIDDEN', 'Role tidak berhak atas endpoint ini.', 403);
    }
    return $user;
}

/** Barista hanya boleh outlet miliknya; admin bebas. */
function requireOutletAccess(array $user, int $outletId): void
{
    if ($user['role'] === 'barista' && (int) ($user['outlet_id'] ?? 0) !== $outletId) {
        respondError('OUTLET_MISMATCH', 'Barista hanya boleh mengakses outlet miliknya.', 403, [
            'outlet_id' => $user['outlet_id'] === null ? null : (int) $user['outlet_id'],
        ]);
    }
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

// Rate limit hanya disimulasikan lewat header skenario (berlaku di endpoint mana pun).
if (scenario('TOO_MANY_REQUESTS')) {
    respondTooManyRequests();
}

$state = loadState();

// ---------------------------------------------------------------------------
// 0. Utilitas lokal
// ---------------------------------------------------------------------------

if ($method === 'POST' && $path === '/api/v1/_mock/reset') {
    $state = seedState();
    saveState($state);
    respondSuccess([
        'outlets' => count($state['outlets']),
        'categories' => count($state['categories']),
        'menus' => count($state['menus']),
        'users' => count($state['users']),
        'orders' => count($state['orders']),
    ], 'State mock berhasil di-reset ke kondisi awal');
}

// ---------------------------------------------------------------------------
// 1. Autentikasi
// ---------------------------------------------------------------------------

if ($method === 'POST' && $path === '/api/v1/auth/register') {
    $name = trim((string) ($body['name'] ?? ''));
    $email = strtolower(trim((string) ($body['email'] ?? '')));
    $phone = normalizePhone($body['phone_number'] ?? '');
    $password = (string) ($body['password'] ?? '');

    $fields = [];
    if ($name === '') {
        $fields['name'] = 'Nama wajib diisi.';
    } elseif (textLength($name) > 100) {
        $fields['name'] = 'Nama maksimal 100 karakter.';
    }
    if ($email === '' || filter_var($email, FILTER_VALIDATE_EMAIL) === false) {
        $fields['email'] = 'Email wajib diisi dengan format yang valid.';
    } elseif (textLength($email) > 150) {
        $fields['email'] = 'Email maksimal 150 karakter.';
    } elseif (findUserIndexByEmail($state, $email) !== null) {
        $fields['email'] = 'Email sudah terdaftar.';
    }
    if ($phone === '' || !isPhoneValid($phone)) {
        $fields['phone_number'] = 'Nomor HP wajib diisi (contoh: 081234567890).';
    }
    if ($password === '') {
        $fields['password'] = 'Password wajib diisi.';
    } elseif (strlen($password) < 8) {
        $fields['password'] = 'Password minimal 8 karakter.';
    }
    if ($fields !== []) {
        failFields($fields, 'Data registrasi belum lengkap atau tidak valid.');
    }

    $user = [
        'id' => nextId($state['users']),
        'name' => $name,
        'email' => $email,
        'phone_number' => $phone,
        'password' => $password,
        'profile_photo_url' => null,
        'role' => 'customer',
        'outlet_id' => null,
        'is_active' => true,
        'created_at' => serverTime(),
        'token' => null,
    ];
    $token = 'mock_token_' . $user['id'] . '_customer';
    $user['token'] = $token;

    $state['users'][] = $user;
    saveState($state);

    respondSuccess(['token' => $token, 'user' => userResource($user)], 'Registrasi berhasil', 201);
}

if ($method === 'POST' && $path === '/api/v1/auth/login') {
    $email = strtolower(trim((string) ($body['email'] ?? '')));
    $password = (string) ($body['password'] ?? '');

    $fields = [];
    if ($email === '' || filter_var($email, FILTER_VALIDATE_EMAIL) === false) {
        $fields['email'] = 'Email wajib diisi dengan format yang valid.';
    }
    if ($password === '') {
        $fields['password'] = 'Password wajib diisi.';
    }
    if ($fields !== []) {
        failFields($fields, 'Data login belum lengkap atau tidak valid.');
    }

    $index = findUserIndexByEmail($state, $email);
    if ($index === null || (string) $state['users'][$index]['password'] !== $password) {
        respondError('INVALID_CREDENTIALS', 'Email atau password salah.', 401);
    }
    if (empty($state['users'][$index]['is_active'])) {
        respondError('ACCOUNT_INACTIVE', 'Akun dinonaktifkan.', 403);
    }

    $token = 'mock_token_' . $state['users'][$index]['id'] . '_' . $state['users'][$index]['role'];
    $state['users'][$index]['token'] = $token;
    saveState($state);

    respondSuccess([
        'token' => $token,
        'user' => userResource($state['users'][$index]),
    ], 'Login berhasil');
}

if ($method === 'POST' && $path === '/api/v1/auth/logout') {
    $user = requireAuth($state);
    $index = indexOfId($state['users'], (int) $user['id']);
    if ($index !== null) {
        $state['users'][$index]['token'] = null;
        saveState($state);
    }
    respondSuccess(null, 'Logout berhasil');
}

if ($method === 'GET' && $path === '/api/v1/auth/me') {
    $user = requireAuth($state);
    respondSuccess(userResource($user), 'Profil pengguna berhasil dimuat');
}

if ($method === 'POST' && $path === '/api/v1/auth/forgot-password') {
    $email = strtolower(trim((string) ($body['email'] ?? '')));
    if ($email === '' || filter_var($email, FILTER_VALIDATE_EMAIL) === false) {
        failFields(['email' => 'Email wajib diisi dengan format yang valid.']);
    }
    if (textLength($email) > 150) {
        failFields(['email' => 'Email maksimal 150 karakter.']);
    }

    // Anti-enumerasi: respons selalu sama, OTP hanya dibuat untuk akun aktif.
    $index = findUserIndexByEmail($state, $email);
    if ($index !== null && !empty($state['users'][$index]['is_active'])) {
        $otp = (string) random_int(100000, 999999);
        $state['otp'][$email] = [
            'code' => $otp,
            'expires_at' => time() + OTP_TTL_SECONDS,
            'attempts' => 0,
        ];
        saveState($state);
        error_log("[mock-api] OTP {$email}: {$otp} (berlaku 10 menit)");
    }

    respondSuccess(['expires_in' => OTP_TTL_SECONDS, 'resend_after' => 60], 'Jika email terdaftar, kode OTP telah dikirim.');
}

if ($method === 'POST' && $path === '/api/v1/auth/reset-password') {
    $email = strtolower(trim((string) ($body['email'] ?? '')));
    $otp = trim((string) ($body['otp'] ?? ''));
    $password = (string) ($body['password'] ?? '');
    $confirmation = (string) ($body['password_confirmation'] ?? '');

    $fields = [];
    if ($email === '' || filter_var($email, FILTER_VALIDATE_EMAIL) === false) {
        $fields['email'] = 'Email wajib diisi dengan format yang valid.';
    }
    if (preg_match('/^\d{6}$/', $otp) !== 1) {
        $fields['otp'] = 'OTP wajib berupa 6 digit angka.';
    }
    if ($password === '') {
        $fields['password'] = 'Password wajib diisi.';
    } elseif (strlen($password) < 8) {
        $fields['password'] = 'Password minimal 8 karakter.';
    } elseif ($password !== $confirmation) {
        $fields['password'] = 'Konfirmasi password tidak cocok.';
    }
    if ($fields !== []) {
        failFields($fields, 'Data reset password belum valid.');
    }

    if (scenario('OTP_INVALID')) {
        respondError('OTP_INVALID', 'Kode OTP salah, atau tidak ada OTP aktif untuk email tersebut.', 422);
    }

    $record = $state['otp'][$email] ?? null;
    if (!is_array($record)) {
        respondError('OTP_INVALID', 'Kode OTP salah, atau tidak ada OTP aktif untuk email tersebut.', 422);
    }
    if ((int) ($record['attempts'] ?? 0) >= OTP_MAX_ATTEMPTS) {
        unset($state['otp'][$email]);
        saveState($state);
        respondError('OTP_ATTEMPTS_EXCEEDED', 'Kode OTP salah 5 kali. Minta kode baru.', 422);
    }
    if (time() > (int) $record['expires_at']) {
        unset($state['otp'][$email]);
        saveState($state);
        respondError('OTP_EXPIRED', 'Kode OTP sudah kedaluwarsa. Minta kode baru.', 422);
    }
    if (!hash_equals((string) $record['code'], $otp)) {
        $record['attempts'] = (int) ($record['attempts'] ?? 0) + 1;
        if ($record['attempts'] >= OTP_MAX_ATTEMPTS) {
            unset($state['otp'][$email]);
            saveState($state);
            respondError('OTP_ATTEMPTS_EXCEEDED', 'Kode OTP salah 5 kali. Minta kode baru.', 422);
        }
        $state['otp'][$email] = $record;
        saveState($state);
        respondError('OTP_INVALID', 'Kode OTP salah.', 422, [
            'remaining_attempts' => OTP_MAX_ATTEMPTS - (int) $record['attempts'],
        ]);
    }

    $index = findUserIndexByEmail($state, $email);
    if ($index === null) {
        unset($state['otp'][$email]);
        saveState($state);
        respondError('OTP_INVALID', 'Kode OTP salah, atau tidak ada OTP aktif untuk email tersebut.', 422);
    }

    $resetUserId = (int) $state['users'][$index]['id'];
    $state['users'][$index]['password'] = $password;
    $state['users'][$index]['token'] = null; // semua token lama dicabut
    $state['device_tokens'] = array_values(array_filter(
        $state['device_tokens'],
        static fn(array $row): bool => (int) ($row['user_id'] ?? 0) !== $resetUserId
    ));
    unset($state['otp'][$email]);
    saveState($state);

    respondSuccess(null, 'Password berhasil direset. Silakan login ulang.');
}

// ---------------------------------------------------------------------------
// 2. Pengaturan akun (semua role)
// ---------------------------------------------------------------------------

if ($method === 'PUT' && $path === '/api/v1/profile') {
    $user = requireAuth($state);
    $index = indexOfId($state['users'], (int) $user['id']);

    $name = trim((string) ($body['name'] ?? ''));
    $email = strtolower(trim((string) ($body['email'] ?? '')));
    $phone = normalizePhone($body['phone_number'] ?? '');

    $fields = [];
    if ($name === '') {
        $fields['name'] = 'Nama wajib diisi.';
    } elseif (textLength($name) > 100) {
        $fields['name'] = 'Nama maksimal 100 karakter.';
    }
    if ($email === '' || filter_var($email, FILTER_VALIDATE_EMAIL) === false) {
        $fields['email'] = 'Email wajib diisi dengan format yang valid.';
    } elseif (textLength($email) > 150) {
        $fields['email'] = 'Email maksimal 150 karakter.';
    } else {
        $other = findUserIndexByEmail($state, $email);
        if ($other !== null && $other !== $index) {
            $fields['email'] = 'Email sudah dipakai akun lain.';
        }
    }
    if ($phone !== '' && !isPhoneValid($phone)) {
        $fields['phone_number'] = 'Format nomor HP tidak valid (contoh: 081234567890).';
    } elseif ($phone === '' && $user['role'] === 'customer') {
        $fields['phone_number'] = 'Nomor HP wajib diisi untuk pelanggan.';
    }
    if ($fields !== []) {
        failFields($fields, 'Perubahan profil belum valid.');
    }

    $state['users'][$index]['name'] = $name;
    $state['users'][$index]['email'] = $email;
    $state['users'][$index]['phone_number'] = $phone === '' ? null : $phone;
    saveState($state);

    respondSuccess(userResource($state['users'][$index]), 'Profil berhasil diperbarui');
}

if ($method === 'POST' && $path === '/api/v1/profile/photo') {
    $user = requireAuth($state);
    $index = indexOfId($state['users'], (int) $user['id']);

    $file = $_FILES['photo'] ?? null;
    if (!is_array($file) || (int) ($file['error'] ?? UPLOAD_ERR_NO_FILE) === UPLOAD_ERR_NO_FILE) {
        failFields(['photo' => 'File foto wajib diunggah.'], 'Foto profil belum valid.');
    }

    $extension = strtolower(pathinfo((string) ($file['name'] ?? ''), PATHINFO_EXTENSION));
    if (!in_array($extension, ['jpg', 'jpeg', 'png', 'webp'], true)) {
        failFields(['photo' => 'Format harus jpg, jpeg, png, atau webp.'], 'Foto profil belum valid.');
    }
    if ((int) ($file['size'] ?? 0) > 2 * 1024 * 1024) {
        failFields(['photo' => 'Ukuran maksimal 2 MB.'], 'Foto profil belum valid.');
    }

    // shortcut: mock tidak menyimpan berkas, hanya URL placeholder (upload nyata di backend).
    $state['users'][$index]['profile_photo_url'] = 'https://placehold.co/400x400?text=' . rawurlencode((string) $user['name']);
    saveState($state);

    respondSuccess(userResource($state['users'][$index]), 'Foto profil berhasil diperbarui');
}

if ($method === 'DELETE' && $path === '/api/v1/profile/photo') {
    $user = requireAuth($state);
    $index = indexOfId($state['users'], (int) $user['id']);

    $state['users'][$index]['profile_photo_url'] = null;
    saveState($state);

    respondSuccess(userResource($state['users'][$index]), 'Foto profil berhasil dihapus');
}

if ($method === 'PUT' && $path === '/api/v1/profile/password') {
    $user = requireAuth($state);
    $index = indexOfId($state['users'], (int) $user['id']);

    $current = (string) ($body['current_password'] ?? '');
    $password = (string) ($body['password'] ?? '');
    $confirmation = (string) ($body['password_confirmation'] ?? '');

    $fields = [];
    if ($current === '') {
        $fields['current_password'] = 'Password lama wajib diisi.';
    }
    if ($password === '') {
        $fields['password'] = 'Password baru wajib diisi.';
    } elseif (strlen($password) < 8) {
        $fields['password'] = 'Password minimal 8 karakter.';
    } elseif ($password !== $confirmation) {
        $fields['password'] = 'Konfirmasi password tidak cocok.';
    } elseif ($password === $current) {
        $fields['password'] = 'Password baru harus berbeda dari password lama.';
    }
    if ($fields !== []) {
        failFields($fields, 'Perubahan password belum valid.');
    }

    if (!hash_equals((string) $state['users'][$index]['password'], $current)) {
        respondError('CURRENT_PASSWORD_INVALID', 'Password lama salah.', 422);
    }

    $state['users'][$index]['password'] = $password;
    saveState($state);

    respondSuccess(null, 'Password berhasil diperbarui');
}

// ---------------------------------------------------------------------------
// 2b. Device token push notification (customer)
// ---------------------------------------------------------------------------

function deviceTokenResource(array $row): array
{
    return [
        'id' => (int) $row['id'],
        'platform' => (string) $row['platform'],
        'last_used_at' => (string) $row['last_used_at'],
    ];
}

if ($method === 'POST' && $path === '/api/v1/device-tokens') {
    $user = requireRole($state, ['customer']);

    $token = trim((string) ($body['token'] ?? ''));
    $platform = strtolower(trim((string) ($body['platform'] ?? '')));

    $fields = [];
    if ($token === '') {
        $fields['token'] = 'Token perangkat wajib diisi.';
    } elseif (textLength($token) < 10 || textLength($token) > 255) {
        $fields['token'] = 'Token perangkat harus 10–255 karakter.';
    }
    if (!in_array($platform, ['android', 'ios'], true)) {
        $fields['platform'] = 'Platform harus android atau ios.';
    }
    if ($fields !== []) {
        failFields($fields, 'Data device token belum valid.');
    }

    $now = serverTime();
    $foundIndex = null;
    foreach ($state['device_tokens'] as $idx => $row) {
        if ((string) ($row['token'] ?? '') === $token) {
            $foundIndex = (int) $idx;
            break;
        }
    }

    if ($foundIndex !== null) {
        // Auto-reassign kepemilikan jika ganti akun di perangkat yang sama.
        $state['device_tokens'][$foundIndex]['user_id'] = (int) $user['id'];
        $state['device_tokens'][$foundIndex]['platform'] = $platform;
        $state['device_tokens'][$foundIndex]['last_used_at'] = $now;
        $record = $state['device_tokens'][$foundIndex];
    } else {
        $record = [
            'id' => nextId($state['device_tokens']),
            'user_id' => (int) $user['id'],
            'token' => $token,
            'platform' => $platform,
            'last_used_at' => $now,
        ];
        $state['device_tokens'][] = $record;
    }

    saveState($state);
    respondSuccess(deviceTokenResource($record), 'Device token berhasil didaftarkan');
}

if ($method === 'DELETE' && $path === '/api/v1/device-tokens') {
    $user = requireRole($state, ['customer']);

    $token = trim((string) ($body['token'] ?? ''));
    $fields = [];
    if ($token === '') {
        $fields['token'] = 'Token perangkat wajib diisi.';
    } elseif (textLength($token) < 10 || textLength($token) > 255) {
        $fields['token'] = 'Token perangkat harus 10–255 karakter.';
    }
    if ($fields !== []) {
        failFields($fields, 'Data device token belum valid.');
    }

    $userId = (int) $user['id'];
    $state['device_tokens'] = array_values(array_filter(
        $state['device_tokens'],
        static fn(array $row): bool => !((int) ($row['user_id'] ?? 0) === $userId && (string) ($row['token'] ?? '') === $token)
    ));
    saveState($state);

    respondSuccess(null, 'Device token berhasil dihapus');
}

// ---------------------------------------------------------------------------
// 3. Katalog publik
// ---------------------------------------------------------------------------

if ($method === 'GET' && $path === '/api/v1/outlets') {
    $outlets = [];
    foreach ($state['outlets'] as $outlet) {
        if (empty($outlet['is_active']) || !empty($outlet['deleted_at'])) {
            continue;
        }
        $outlets[] = publicOutlet($outlet);
    }
    usort($outlets, static fn(array $a, array $b): int => $a['id'] <=> $b['id']);

    respondSuccess($outlets, 'Daftar outlet berhasil dimuat');
}

if ($method === 'GET' && $path === '/api/v1/categories') {
    $categories = [];
    foreach ($state['categories'] as $category) {
        if (!empty($category['deleted_at'])) {
            continue;
        }
        $categories[] = $category;
    }
    usort($categories, static fn(array $a, array $b): int => [(int) $a['sort_order'], (int) $a['id']] <=> [(int) $b['sort_order'], (int) $b['id']]);

    respondSuccess(array_map('categoryResource', $categories), 'Daftar kategori berhasil dimuat');
}

if ($method === 'GET' && preg_match('#^/api/v1/outlets/(\d+)/menus$#', $path, $matches) === 1) {
    $outletId = (int) $matches[1];
    $outlet = findOutlet($state, $outletId);
    if ($outlet === null || empty($outlet['is_active'])) {
        respondError('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan atau tidak aktif.', 404);
    }

    $categoryIdFilter = queryInt('category_id');
    $searchFilter = strtolower(queryString('search'));

    $menus = [];
    foreach ($state['menus'] as $menu) {
        if (!empty($menu['deleted_at']) || empty($menu['is_active'])) {
            continue;
        }
        if ($categoryIdFilter !== null && (int) $menu['category_id'] !== $categoryIdFilter) {
            continue;
        }
        if ($searchFilter !== '' && !str_contains(strtolower((string) $menu['name']), $searchFilter)) {
            continue;
        }

        $menus[] = menuResource(
            $menu,
            findCategory($state, (int) $menu['category_id']),
            isMenuAvailableAtOutlet($state, $outletId, (int) $menu['id'])
        );
    }

    respondSuccess([
        'outlet' => publicOutlet($outlet),
        'menus' => $menus,
    ], 'Katalog menu outlet berhasil dimuat');
}

// ---------------------------------------------------------------------------
// 4. Pesanan — pelanggan
// ---------------------------------------------------------------------------

if ($method === 'GET' && $path === '/api/v1/orders') {
    $user = requireRole($state, ['customer']);

    $rows = array_values(array_filter(
        $state['orders'],
        static fn(array $o): bool => (int) $o['customer_id'] === (int) $user['id']
    ));

    // group (API_SPECS) dengan fallback scope (nama param versi openapi/mock lama).
    $group = strtolower(queryString('group') ?: queryString('scope'));
    if ($group === 'active') {
        $rows = array_values(array_filter($rows, static fn(array $o): bool => in_array($o['status'], ACTIVE_STATUSES, true)));
    } elseif ($group === 'history') {
        $rows = array_values(array_filter($rows, static fn(array $o): bool => in_array($o['status'], HISTORY_STATUSES, true)));
    }

    usort($rows, static fn(array $a, array $b): int => strcmp((string) $b['created_at'], (string) $a['created_at']));

    respondSuccess(array_map(static fn(array $o): array => orderResource($state, $o), $rows), 'Daftar pesanan berhasil dimuat');
}

if ($method === 'POST' && $path === '/api/v1/orders') {
    $user = requireRole($state, ['customer']);

    if (scenario('PHONE_NUMBER_REQUIRED') || empty($user['phone_number'])) {
        respondError('PHONE_NUMBER_REQUIRED', 'Nomor HP wajib terdaftar sebelum melakukan pemesanan.', 422);
    }

    $outletId = filter_var($body['outlet_id'] ?? null, FILTER_VALIDATE_INT);
    if ($outletId === false || $outletId < 1) {
        failFields(['outlet_id' => 'outlet_id wajib berupa angka.']);
    }
    $outlet = findOutlet($state, (int) $outletId);
    if ($outlet === null || empty($outlet['is_active'])) {
        respondError('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan atau tidak aktif.', 404);
    }

    if (scenario('OUTLET_CLOSED') || (!hoursCheckDisabled() && !isOutletOpenNow($outlet))) {
        outletClosedError($outlet);
    }

    $pickupDate = trim((string) ($body['pickup_date'] ?? ''));
    if ($pickupDate === '') {
        $pickupDate = date('Y-m-d');
    } elseif (!isDateString($pickupDate)) {
        failFields(['pickup_date' => 'Format pickup_date harus YYYY-MM-DD.']);
    }
    if (scenario('PICKUP_DATE_INVALID') || $pickupDate !== date('Y-m-d')) {
        respondError('PICKUP_DATE_INVALID', 'Pesanan hanya dapat dibuat untuk pengambilan hari ini (' . date('Y-m-d') . ').', 422);
    }

    $note = $body['customer_note'] ?? null;
    if ($note !== null) {
        if (!is_string($note)) {
            failFields(['customer_note' => 'customer_note harus berupa teks.']);
        }
        if (textLength($note) > 500) {
            failFields(['customer_note' => 'customer_note maksimal 500 karakter.']);
        }
    }

    $rawItems = $body['items'] ?? null;
    if (!is_array($rawItems) || $rawItems === []) {
        failFields(['items' => 'items wajib berisi minimal 1 menu.']);
    }

    $qtyByMenu = [];
    $itemFields = [];
    foreach ($rawItems as $index => $item) {
        if (!is_array($item)) {
            $itemFields["items.{$index}"] = 'Item harus berupa objek.';
            continue;
        }
        $menuId = filter_var($item['menu_id'] ?? null, FILTER_VALIDATE_INT);
        if ($menuId === false || $menuId < 1) {
            $itemFields["items.{$index}.menu_id"] = 'menu_id wajib berupa angka positif.';
        }
        $quantity = filter_var($item['quantity'] ?? null, FILTER_VALIDATE_INT);
        if ($quantity === false || $quantity < 1) {
            $itemFields["items.{$index}.quantity"] = 'quantity wajib berupa angka minimal 1.';
        }
        if (isset($itemFields["items.{$index}.menu_id"], $itemFields["items.{$index}.quantity"])) {
            continue;
        }
        $qtyByMenu[(int) $menuId] = ($qtyByMenu[(int) $menuId] ?? 0) + (int) $quantity;
    }
    if ($itemFields !== []) {
        failFields($itemFields, 'Item pesanan belum valid.');
    }

    // Batas 3 pesanan aktif per pelanggan (sejalan backend OrderService).
    $activeCount = count(array_filter(
        $state['orders'],
        static fn(array $o): bool => (int) $o['customer_id'] === (int) $user['id'] && in_array($o['status'], ACTIVE_STATUSES, true)
    ));
    if (scenario('ACTIVE_ORDER_LIMIT_REACHED') || $activeCount >= MAX_ACTIVE_ORDERS) {
        respondError('ACTIVE_ORDER_LIMIT_REACHED', 'Anda masih memiliki ' . MAX_ACTIVE_ORDERS . ' pesanan aktif. Selesaikan pesanan sebelumnya terlebih dahulu.', 422);
    }

    $orderItems = [];
    $totalAmount = 0;
    foreach ($qtyByMenu as $menuId => $quantity) {
        if (scenario('MAX_QUANTITY_EXCEEDED') || $quantity > MAX_QTY_PER_MENU) {
            respondError('MAX_QUANTITY_EXCEEDED', 'Maksimal ' . MAX_QTY_PER_MENU . ' porsi per menu dalam satu pesanan.', 422, [
                'violations' => [[
                    'menu_id' => $menuId,
                    'requested_quantity' => $quantity,
                    'max_allowed' => MAX_QTY_PER_MENU,
                ]],
            ]);
        }

        $menu = findMenu($state, $menuId);
        if (scenario('MENU_UNAVAILABLE') || $menu === null || !isMenuAvailableAtOutlet($state, (int) $outletId, $menuId)) {
            respondError('MENU_UNAVAILABLE', $menu === null ? 'Sebagian menu pada pesanan Anda tidak tersedia.' : "Menu '{$menu['name']}' sedang habis di outlet ini.", 422, [
                'unavailable_menus' => [['menu_id' => $menuId, 'name' => $menu['name'] ?? 'Menu']],
            ]);
        }

        $unitPrice = (int) $menu['base_price'];
        $subtotal = $unitPrice * $quantity;
        $totalAmount += $subtotal;

        $orderItems[] = [
            'id' => 0, // diisi setelah hitung
            'menu_id' => $menuId,
            'menu_name_snapshot' => $menu['name'],
            'unit_price_snapshot' => $unitPrice,
            'quantity' => $quantity,
            'subtotal' => $subtotal,
        ];
    }

    $createdAt = serverTime();
    $itemBase = nextItemId($state);
    foreach ($orderItems as $i => $item) {
        $orderItems[$i]['id'] = $itemBase + $i;
    }

    $newOrder = [
        'id' => nextId($state['orders'], 100),
        'outlet_id' => (int) $outletId,
        'customer_id' => (int) $user['id'],
        'pickup_code' => generatePickupCode($state, $pickupDate),
        'pickup_date' => $pickupDate,
        'status' => STATUS_MENUNGGU,
        'total_amount' => $totalAmount,
        'customer_note' => $note === null ? null : trim($note),
        'cancel_reason' => null,
        'cancelled_at' => null,
        'created_at' => $createdAt,
        'items' => $orderItems,
        'status_logs' => [[
            'id' => nextStatusLogId($state),
            'from_status' => null,
            'to_status' => STATUS_MENUNGGU,
            'changed_by' => (int) $user['id'],
            'changed_at' => $createdAt,
        ]],
    ];

    $state['orders'][] = $newOrder;
    saveState($state);

    respondSuccess(orderResource($state, $newOrder), 'Pesanan berhasil dibuat', 201);
}

if ($method === 'GET' && preg_match('#^/api/v1/orders/(\d+)$#', $path, $matches) === 1) {
    $user = requireRole($state, ['customer']);

    $index = findOrderIndex($state, (int) $matches[1]);
    if ($index === null || (int) $state['orders'][$index]['customer_id'] !== (int) $user['id']) {
        respondError('RESOURCE_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
    }

    respondSuccess(orderResource($state, $state['orders'][$index]), 'Detail pesanan berhasil dimuat');
}

if ($method === 'POST' && preg_match('#^/api/v1/orders/(\d+)/cancel$#', $path, $matches) === 1) {
    $user = requireRole($state, ['customer']);

    $index = findOrderIndex($state, (int) $matches[1]);
    if ($index === null || (int) $state['orders'][$index]['customer_id'] !== (int) $user['id']) {
        respondError('RESOURCE_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
    }

    $reason = trim((string) ($body['cancel_reason'] ?? ''));
    $fields = [];
    if ($reason === '') {
        $fields['cancel_reason'] = 'Alasan pembatalan wajib diisi.';
    } elseif (textLength($reason) < 5) {
        $fields['cancel_reason'] = 'Alasan pembatalan minimal 5 karakter.';
    } elseif (textLength($reason) > 255) {
        $fields['cancel_reason'] = 'Alasan pembatalan maksimal 255 karakter.';
    }
    if ($fields !== []) {
        failFields($fields, 'Alasan pembatalan belum valid.');
    }

    $order = &$state['orders'][$index];
    if (scenario('ORDER_CANNOT_BE_CANCELLED') || $order['status'] !== STATUS_MENUNGGU) {
        respondError('ORDER_CANNOT_BE_CANCELLED', "Pesanan tidak dapat dibatalkan karena status saat ini sudah '{$order['status']}'.", 422, [
            'current_status' => $order['status'],
            'allowed_status_for_cancel' => STATUS_MENUNGGU,
        ]);
    }

    $order['status'] = STATUS_DIBATALKAN;
    $order['cancel_reason'] = $reason;
    $order['cancelled_at'] = serverTime();
    $order['status_logs'][] = [
        'id' => nextStatusLogId($state),
        'from_status' => STATUS_MENUNGGU,
        'to_status' => STATUS_DIBATALKAN,
        'changed_by' => (int) $user['id'],
        'changed_at' => serverTime(),
    ];
    saveState($state);

    respondSuccess(orderResource($state, $order), 'Pesanan berhasil dibatalkan');
}

// ---------------------------------------------------------------------------
// 5. Operasional — barista & admin
// ---------------------------------------------------------------------------

if ($method === 'GET' && preg_match('#^/api/v1/admin/outlets/(\d+)/orders$#', $path, $matches) === 1) {
    $user = requireRole($state, ['barista', 'admin']);
    $outletId = (int) $matches[1];
    requireOutletAccess($user, $outletId);

    if (findOutlet($state, $outletId) === null) {
        respondError('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan.', 404);
    }

    $statusFilter = csvStatuses(queryString('status'));
    if ($statusFilter === []) {
        $statusFilter = [STATUS_MENUNGGU, STATUS_DIPROSES, STATUS_SIAP_DIAMBIL];
    } elseif (array_diff($statusFilter, ORDER_STATUSES) !== []) {
        respondError('VALIDATION_ERROR', 'Salah satu nilai status tidak dikenal.', 422, [
            'allowed_statuses' => ORDER_STATUSES,
        ]);
    }

    $dateFilter = queryString('date');
    if ($dateFilter === 'today') {
        $dateFilter = date('Y-m-d');
    } elseif ($dateFilter !== '' && !isDateString($dateFilter)) {
        failFields(['date' => 'Format date harus YYYY-MM-DD atau "today".']);
    }

    $rows = array_values(array_filter($state['orders'], static function (array $order) use ($outletId, $statusFilter, $dateFilter): bool {
        if ((int) $order['outlet_id'] !== $outletId) {
            return false;
        }
        if (!in_array($order['status'], $statusFilter, true)) {
            return false;
        }
        if ($dateFilter !== '' && ($order['pickup_date'] ?? '') !== $dateFilter) {
            return false;
        }
        return true;
    }));

    usort($rows, static fn(array $a, array $b): int => strcmp((string) $a['created_at'], (string) $b['created_at']));

    respondSuccess(array_map(static fn(array $o): array => orderResource($state, $o, true), $rows), 'Daftar antrean pesanan outlet berhasil dimuat');
}

if ($method === 'PATCH' && preg_match('#^/api/v1/admin/outlets/(\d+)/orders/(\d+)/status$#', $path, $matches) === 1) {
    $user = requireRole($state, ['barista', 'admin']);
    $outletId = (int) $matches[1];
    requireOutletAccess($user, $outletId);

    $index = findOrderIndex($state, (int) $matches[2]);
    if ($index === null || (int) $state['orders'][$index]['outlet_id'] !== $outletId) {
        respondError('RESOURCE_NOT_FOUND', 'Pesanan tidak ditemukan pada outlet ini.', 404);
    }

    $targetStatus = strtoupper(trim((string) ($body['status'] ?? '')));
    if ($targetStatus === '') {
        failFields(['status' => 'Nilai status tidak boleh kosong.']);
    }
    if (!in_array($targetStatus, ORDER_STATUSES, true)) {
        failFields(['status' => "Status '{$targetStatus}' tidak dikenal."], 'Nilai status tidak dikenal.');
    }

    $currentStatus = $state['orders'][$index]['status'];

    // Pembatalan hanya sah dari MENUNGGU; dari status lain = ORDER_CANNOT_BE_CANCELLED.
    if ($targetStatus === STATUS_DIBATALKAN && !in_array($currentStatus, [STATUS_MENUNGGU, STATUS_DIBATALKAN], true)) {
        if (!scenario('ORDER_CANNOT_BE_CANCELLED') && !scenario('INVALID_STATUS_TRANSITION')) {
            respondError('ORDER_CANNOT_BE_CANCELLED', "Pesanan sudah {$currentStatus} dan tidak dapat dibatalkan.", 422, [
                'current_status' => $currentStatus,
                'allowed_status_for_cancel' => STATUS_MENUNGGU,
            ]);
        }
    }

    if (scenario('INVALID_STATUS_TRANSITION') || !in_array($targetStatus, ALLOWED_TRANSITIONS[$currentStatus] ?? [], true)) {
        respondError('INVALID_STATUS_TRANSITION', "Transisi status dari '{$currentStatus}' ke '{$targetStatus}' tidak diizinkan.", 422, [
            'current_status' => $currentStatus,
            'allowed_next_statuses' => ALLOWED_TRANSITIONS[$currentStatus] ?? [],
        ]);
    }

    $cancelReason = '';
    if ($targetStatus === STATUS_DIBATALKAN) {
        $cancelReason = trim((string) ($body['cancel_reason'] ?? ''));
        $fields = [];
        if ($cancelReason === '') {
            $fields['cancel_reason'] = 'cancel_reason wajib diisi saat status DIBATALKAN.';
        } elseif (textLength($cancelReason) < 5) {
            $fields['cancel_reason'] = 'cancel_reason minimal 5 karakter.';
        } elseif (textLength($cancelReason) > 255) {
            $fields['cancel_reason'] = 'cancel_reason maksimal 255 karakter.';
        }
        if ($fields !== []) {
            failFields($fields, 'Alasan pembatalan belum valid.');
        }
    }

    $changedAt = serverTime();
    $order = &$state['orders'][$index];
    $order['status'] = $targetStatus;
    if ($targetStatus === STATUS_DIBATALKAN) {
        $order['cancel_reason'] = $cancelReason;
        $order['cancelled_at'] = $changedAt;
    }
    $order['status_logs'][] = [
        'id' => nextStatusLogId($state),
        'from_status' => $currentStatus,
        'to_status' => $targetStatus,
        'changed_by' => (int) $user['id'],
        'changed_at' => $changedAt,
    ];
    saveState($state);

    if (in_array($targetStatus, [STATUS_SIAP_DIAMBIL, STATUS_DIBATALKAN], true)) {
        $customerTokens = array_values(array_filter(
            $state['device_tokens'],
            static fn(array $row): bool => (int) ($row['user_id'] ?? 0) === (int) $order['customer_id']
        ));
        error_log(sprintf(
            '[mock-api] FCM push order #%d (%s -> %s) ke %d perangkat customer #%d',
            (int) $order['id'],
            $order['pickup_code'],
            $targetStatus,
            count($customerTokens),
            (int) $order['customer_id']
        ));
    }

    respondSuccess(orderResource($state, $order, true), "Status pesanan diperbarui ke {$targetStatus}");
}

if ($method === 'PATCH' && preg_match('#^/api/v1/admin/outlets/(\d+)/menus/(\d+)/availability$#', $path, $matches) === 1) {
    $user = requireRole($state, ['barista', 'admin']);
    $outletId = (int) $matches[1];
    requireOutletAccess($user, $outletId);

    if (findOutlet($state, $outletId) === null) {
        respondError('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan.', 404);
    }
    $menuId = (int) $matches[2];
    $menu = findMenu($state, $menuId);
    if ($menu === null) {
        respondError('RESOURCE_NOT_FOUND', 'Menu tidak ditemukan.', 404);
    }
    if (!isset($state['outlet_menus'][$outletId . '_' . $menuId])) {
        respondError('RESOURCE_NOT_FOUND', 'Menu tidak terdaftar di outlet ini.', 404);
    }

    if (!array_key_exists('is_available', $body) || $body['is_available'] === null) {
        failFields(['is_available' => 'is_available wajib dikirim (true atau false).']);
    }
    $flag = parseBool($body['is_available']);
    if ($flag === null) {
        failFields(['is_available' => 'is_available wajib bernilai true atau false.']);
    }

    $key = $outletId . '_' . $menuId;
    if ($flag) {
        unset($state['unavailable'][$key]);
    } else {
        $state['unavailable'][$key] = true;
    }
    saveState($state);

    respondSuccess([
        'outlet_id' => $outletId,
        'menu_id' => $menuId,
        'is_available' => $flag,
    ], 'Ketersediaan menu diperbarui');
}

// Riwayat pesanan (WAJIB didaftarkan sebelum /admin/orders/{orderId}).
if ($method === 'GET' && $path === '/api/v1/admin/orders/history') {
    $user = requireRole($state, ['barista', 'admin']);

    $outletFilter = queryInt('outlet_id');
    if ($user['role'] === 'barista') {
        $ownOutlet = (int) ($user['outlet_id'] ?? 0);
        if ($outletFilter !== null && $outletFilter !== $ownOutlet) {
            respondError('OUTLET_MISMATCH', 'Barista hanya boleh melihat outlet miliknya.', 403, [
                'outlet_id' => $ownOutlet,
            ]);
        }
        $outletFilter = $outletFilter ?? $ownOutlet;
    } elseif ($outletFilter !== null && findOutlet($state, $outletFilter) === null) {
        respondError('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan.', 404);
    }

    $statusFilter = csvStatuses(queryString('status')) ?: HISTORY_STATUSES;
    if (array_diff($statusFilter, ORDER_STATUSES) !== []) {
        respondError('VALIDATION_ERROR', 'Salah satu nilai status tidak dikenal.', 422, [
            'allowed_statuses' => ORDER_STATUSES,
        ]);
    }

    $dateFrom = queryString('date_from');
    $dateTo = queryString('date_to');
    if ($dateFrom !== '' && !isDateString($dateFrom)) {
        failFields(['date_from' => 'Format date_from harus YYYY-MM-DD.']);
    }
    if ($dateTo !== '' && !isDateString($dateTo)) {
        failFields(['date_to' => 'Format date_to harus YYYY-MM-DD.']);
    }
    if ($dateFrom !== '' && $dateTo !== '' && $dateTo < $dateFrom) {
        failFields(['date_to' => 'date_to harus lebih besar atau sama dengan date_from.']);
    }

    $search = trim(queryString('search'));
    $rows = array_values(array_filter($state['orders'], static function (array $order) use ($outletFilter, $statusFilter, $dateFrom, $dateTo, $search, $state): bool {
        if ($outletFilter !== null && (int) $order['outlet_id'] !== $outletFilter) {
            return false;
        }
        if (!in_array($order['status'], $statusFilter, true)) {
            return false;
        }
        $pickupDate = (string) ($order['pickup_date'] ?? '');
        if ($dateFrom !== '' && $pickupDate < $dateFrom) {
            return false;
        }
        if ($dateTo !== '' && $pickupDate > $dateTo) {
            return false;
        }
        if ($search !== '') {
            $customer = findUser($state, (int) $order['customer_id'], true);
            $byCode = str_contains(strtoupper((string) $order['pickup_code']), strtoupper($search));
            $byName = $customer !== null && str_contains(strtolower((string) $customer['name']), strtolower($search));
            $byPhone = $customer !== null && str_contains(strtolower((string) ($customer['phone_number'] ?? '')), strtolower($search));
            if (!$byCode && !$byName && !$byPhone) {
                return false;
            }
        }
        return true;
    }));

    usort($rows, static fn(array $a, array $b): int => strcmp((string) $b['created_at'], (string) $a['created_at']));

    respondPaginated(array_map(static fn(array $o): array => orderResource($state, $o, true), $rows), 'Riwayat pesanan berhasil dimuat');
}

if ($method === 'GET' && preg_match('#^/api/v1/admin/orders/(\d+)$#', $path, $matches) === 1) {
    $user = requireRole($state, ['barista', 'admin']);

    $index = findOrderIndex($state, (int) $matches[1]);
    if ($index === null) {
        respondError('RESOURCE_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
    }
    if ($user['role'] === 'barista' && (int) $state['orders'][$index]['outlet_id'] !== (int) $user['outlet_id']) {
        respondError('OUTLET_MISMATCH', 'Barista hanya boleh mengakses outlet miliknya.', 403, [
            'outlet_id' => (int) $user['outlet_id'],
        ]);
    }

    respondSuccess(orderResource($state, $state['orders'][$index], true, true), 'Detail pesanan berhasil dimuat');
}

// ---------------------------------------------------------------------------
// 6. Manajemen Outlet — admin
// ---------------------------------------------------------------------------

/** Validasi payload outlet (POST penuh / PUT hasil merge) → data ternormalisasi. */
function validateOutletPayload(array $input, array $state, ?int $ignoreId = null): array
{
    $fields = [];
    $code = strtoupper(trim((string) ($input['code'] ?? '')));
    $name = trim((string) ($input['name'] ?? ''));
    $location = trim((string) ($input['location_detail'] ?? ''));
    $open = trim((string) ($input['open_time'] ?? ''));
    $close = trim((string) ($input['close_time'] ?? ''));
    $isActive = parseBool($input['is_active'] ?? true);
    $timePattern = '/^([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?$/';

    if ($code === '') {
        $fields['code'] = 'Kode outlet wajib diisi.';
    } elseif (strlen($code) > 20) {
        $fields['code'] = 'Kode outlet maksimal 20 karakter.';
    } else {
        // code unik termasuk outlet yang sudah dihapus
        foreach ($state['outlets'] as $outlet) {
            if ((int) $outlet['id'] !== (int) $ignoreId && strtoupper((string) $outlet['code']) === $code) {
                $fields['code'] = 'Kode outlet sudah dipakai.';
                break;
            }
        }
    }

    if ($name === '') {
        $fields['name'] = 'Nama outlet wajib diisi.';
    } elseif (textLength($name) > 100) {
        $fields['name'] = 'Nama outlet maksimal 100 karakter.';
    }

    if ($location === '') {
        $fields['location_detail'] = 'Lokasi outlet wajib diisi.';
    } elseif (textLength($location) > 255) {
        $fields['location_detail'] = 'Lokasi maksimal 255 karakter.';
    }

    if ($open === '' || preg_match($timePattern, $open) !== 1) {
        $fields['open_time'] = 'Jam buka wajib berformat HH:mm atau HH:mm:ss.';
    }
    if ($close === '' || preg_match($timePattern, $close) !== 1) {
        $fields['close_time'] = 'Jam tutup wajib berformat HH:mm atau HH:mm:ss.';
    }
    if (!isset($fields['open_time'], $fields['close_time']) && $close <= $open) {
        $fields['close_time'] = 'Jam tutup harus setelah jam buka.';
    }
    if ($isActive === null) {
        $fields['is_active'] = 'is_active harus bernilai boolean.';
    }

    if ($fields !== []) {
        failFields($fields, 'Data outlet belum valid.');
    }

    return [
        'code' => $code,
        'name' => $name,
        'location_detail' => $location,
        'open_time' => strlen($open) === 5 ? $open . ':00' : $open,
        'close_time' => strlen($close) === 5 ? $close . ':00' : $close,
        'is_active' => $isActive,
    ];
}

if ($method === 'GET' && $path === '/api/v1/admin/outlets') {
    requireRole($state, ['admin']);

    $search = strtolower(trim(queryString('search')));
    $activeFilter = queryString('is_active') === '' ? null : parseBool(queryString('is_active'));
    if (queryString('is_active') !== '' && $activeFilter === null) {
        failFields(['is_active' => 'is_active harus bernilai true atau false.']);
    }

    $rows = array_values(array_filter($state['outlets'], static function (array $outlet) use ($search, $activeFilter): bool {
        if (!empty($outlet['deleted_at'])) {
            return false;
        }
        if ($activeFilter !== null && (bool) ($outlet['is_active'] ?? true) !== $activeFilter) {
            return false;
        }
        if ($search !== '') {
            $haystack = strtolower((string) $outlet['name'] . ' ' . (string) $outlet['code']);
            if (!str_contains($haystack, $search)) {
                return false;
            }
        }
        return true;
    }));
    usort($rows, static fn(array $a, array $b): int => (int) $a['id'] <=> (int) $b['id']);

    respondPaginated(array_map('adminOutletResource', $rows), 'Daftar outlet berhasil dimuat');
}

if ($method === 'GET' && preg_match('#^/api/v1/admin/outlets/(\d+)$#', $path, $matches) === 1) {
    requireRole($state, ['admin']);

    $outlet = findOutlet($state, (int) $matches[1]);
    if ($outlet === null) {
        respondError('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan.', 404);
    }

    respondSuccess(adminOutletResource($outlet), 'Detail outlet berhasil dimuat');
}

if ($method === 'POST' && $path === '/api/v1/admin/outlets') {
    requireRole($state, ['admin']);

    $data = validateOutletPayload($body, $state);

    $outlet = array_merge($data, [
        'id' => nextId($state['outlets']),
        'created_at' => serverTime(),
        'deleted_at' => null,
    ]);
    $state['outlets'][] = $outlet;
    registerOutletsForMenu($state, (int) $outlet['id']);
    saveState($state);

    respondSuccess(adminOutletResource($outlet), 'Outlet berhasil ditambahkan', 201);
}

if ($method === 'PUT' && preg_match('#^/api/v1/admin/outlets/(\d+)$#', $path, $matches) === 1) {
    requireRole($state, ['admin']);

    $index = indexOfId($state['outlets'], (int) $matches[1]);
    if ($index === null || !empty($state['outlets'][$index]['deleted_at'])) {
        respondError('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan.', 404);
    }

    $data = validateOutletPayload(array_merge($state['outlets'][$index], $body), $state, (int) $matches[1]);
    $state['outlets'][$index] = array_merge($state['outlets'][$index], $data);
    saveState($state);

    respondSuccess(adminOutletResource($state['outlets'][$index]), 'Outlet berhasil diperbarui');
}

if ($method === 'DELETE' && preg_match('#^/api/v1/admin/outlets/(\d+)$#', $path, $matches) === 1) {
    requireRole($state, ['admin']);

    $outletId = (int) $matches[1];
    $index = indexOfId($state['outlets'], $outletId);
    if ($index === null || !empty($state['outlets'][$index]['deleted_at'])) {
        respondError('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan.', 404);
    }

    $activeOrders = count(array_filter(
        $state['orders'],
        static fn(array $o): bool => (int) $o['outlet_id'] === $outletId && in_array($o['status'], ACTIVE_STATUSES, true)
    ));
    $activeStaff = count(array_filter(
        $state['users'],
        static fn(array $u): bool => (int) ($u['outlet_id'] ?? 0) === $outletId && !empty($u['is_active']) && empty($u['deleted_at'])
    ));

    if ($activeOrders > 0 || $activeStaff > 0) {
        respondError('OUTLET_IN_USE', 'Outlet masih memiliki pesanan aktif atau staf aktif.', 422, [
            'active_orders' => $activeOrders,
            'active_staff' => $activeStaff,
        ]);
    }

    $state['outlets'][$index]['deleted_at'] = serverTime();
    saveState($state);

    respondSuccess(null, 'Outlet berhasil dihapus');
}

// ---------------------------------------------------------------------------
// 7. Manajemen User — admin
// ---------------------------------------------------------------------------

/** Validasi payload barista (POST penuh / PUT hasil merge) → data ternormalisasi. */
function validateBaristaPayload(array $input, array $state, ?int $ignoreId = null, bool $passwordRequired = true): array
{
    $fields = [];
    $name = trim((string) ($input['name'] ?? ''));
    $email = strtolower(trim((string) ($input['email'] ?? '')));
    $phone = normalizePhone($input['phone_number'] ?? '');
    $password = (string) ($input['password'] ?? '');
    $outletId = filter_var($input['outlet_id'] ?? null, FILTER_VALIDATE_INT);
    $isActive = parseBool($input['is_active'] ?? true);

    if ($name === '') {
        $fields['name'] = 'Nama wajib diisi.';
    } elseif (textLength($name) > 100) {
        $fields['name'] = 'Nama maksimal 100 karakter.';
    }

    if ($email === '' || filter_var($email, FILTER_VALIDATE_EMAIL) === false) {
        $fields['email'] = 'Email wajib diisi dengan format yang valid.';
    } elseif (textLength($email) > 150) {
        $fields['email'] = 'Email maksimal 150 karakter.';
    } else {
        $other = findUserIndexByEmail($state, $email);
        if ($other !== null && $other !== $ignoreId) {
            $fields['email'] = 'Email sudah terdaftar.';
        }
    }

    if ($phone !== '' && !isPhoneValid($phone)) {
        $fields['phone_number'] = 'Format nomor HP tidak valid (contoh: 081234567890).';
    }

    if ($password !== '' && strlen($password) < 8) {
        $fields['password'] = 'Password minimal 8 karakter.';
    } elseif ($password === '' && $passwordRequired) {
        $fields['password'] = 'Password wajib diisi.';
    }

    if ($outletId === false || $outletId < 1) {
        $fields['outlet_id'] = 'outlet_id wajib diisi.';
    } else {
        $outlet = findOutlet($state, (int) $outletId);
        if ($outlet === null || empty($outlet['is_active'])) {
            $fields['outlet_id'] = 'outlet_id harus outlet aktif yang belum dihapus.';
        }
    }

    if ($isActive === null) {
        $fields['is_active'] = 'is_active harus bernilai boolean.';
    }

    if ($fields !== []) {
        failFields($fields, 'Data barista belum valid.');
    }

    return [
        'name' => $name,
        'email' => $email,
        'phone_number' => $phone === '' ? null : $phone,
        'password' => $password,
        'outlet_id' => (int) $outletId,
        'is_active' => $isActive,
    ];
}

if ($method === 'GET' && $path === '/api/v1/admin/users') {
    requireRole($state, ['admin']);

    $roleFilter = strtolower(queryString('role'));
    if ($roleFilter !== '' && !in_array($roleFilter, ['customer', 'barista'], true)) {
        failFields(['role' => 'role harus customer atau barista.']);
    }
    $outletFilter = queryInt('outlet_id');
    $activeFilter = queryString('is_active') === '' ? null : parseBool(queryString('is_active'));
    if (queryString('is_active') !== '' && $activeFilter === null) {
        failFields(['is_active' => 'is_active harus bernilai true atau false.']);
    }
    $search = strtolower(trim(queryString('search')));

    $rows = array_values(array_filter($state['users'], static function (array $user) use ($roleFilter, $outletFilter, $activeFilter, $search): bool {
        if (in_array($user['role'], ['admin'], true) || !empty($user['deleted_at'])) {
            return false;
        }
        if ($roleFilter !== '' && $user['role'] !== $roleFilter) {
            return false;
        }
        if ($outletFilter !== null && (int) ($user['outlet_id'] ?? 0) !== $outletFilter) {
            return false;
        }
        if ($activeFilter !== null && (bool) ($user['is_active'] ?? true) !== $activeFilter) {
            return false;
        }
        if ($search !== '') {
            $haystack = strtolower((string) $user['name'] . ' ' . (string) $user['email'] . ' ' . (string) ($user['phone_number'] ?? ''));
            if (!str_contains($haystack, $search)) {
                return false;
            }
        }
        return true;
    }));
    usort($rows, static fn(array $a, array $b): int => strcmp((string) ($b['created_at'] ?? ''), (string) ($a['created_at'] ?? '')));

    respondPaginated(array_map(static fn(array $u): array => adminUserResource($state, $u), $rows), 'Daftar user berhasil dimuat');
}

if ($method === 'GET' && preg_match('#^/api/v1/admin/users/(\d+)$#', $path, $matches) === 1) {
    requireRole($state, ['admin']);

    $user = findUser($state, (int) $matches[1]);
    if ($user === null || $user['role'] === 'admin') {
        respondError('RESOURCE_NOT_FOUND', 'User tidak ditemukan.', 404);
    }

    respondSuccess(adminUserResource($state, $user), 'Detail user berhasil dimuat');
}

if ($method === 'POST' && $path === '/api/v1/admin/users') {
    requireRole($state, ['admin']);

    if (array_key_exists('role', $body) && $body['role'] !== 'barista') {
        failFields(['role' => 'Role akun yang dibuat selalu barista.'], 'Role tidak didukung.');
    }

    $data = validateBaristaPayload($body, $state);

    $user = array_merge($data, [
        'id' => nextId($state['users']),
        'profile_photo_url' => null,
        'role' => 'barista',
        'created_at' => serverTime(),
        'token' => null,
        'deleted_at' => null,
    ]);
    $state['users'][] = $user;
    saveState($state);

    respondSuccess(adminUserResource($state, $user), 'Akun barista berhasil dibuat', 201);
}

if ($method === 'PUT' && preg_match('#^/api/v1/admin/users/(\d+)$#', $path, $matches) === 1) {
    requireRole($state, ['admin']);

    $index = indexOfId($state['users'], (int) $matches[1]);
    if ($index === null || !empty($state['users'][$index]['deleted_at']) || $state['users'][$index]['role'] === 'admin') {
        respondError('RESOURCE_NOT_FOUND', 'User tidak ditemukan.', 404);
    }
    if ($state['users'][$index]['role'] === 'customer') {
        respondError('USER_NOT_MANAGEABLE', 'Akun customer hanya dapat dibaca.', 403);
    }

    $existing = $state['users'][$index];
    $oldOutletId = $existing['outlet_id'] === null ? null : (int) $existing['outlet_id'];
    unset($existing['password']);

    $data = validateBaristaPayload(array_merge($existing, $body), $state, $index, false);
    $newPassword = $data['password'];
    unset($data['password']);

    $state['users'][$index] = array_merge($state['users'][$index], $data);
    if ($newPassword !== '') {
        $state['users'][$index]['password'] = $newPassword;
    }

    $revoke = $newPassword !== ''
        || empty($state['users'][$index]['is_active'])
        || $oldOutletId !== (int) $state['users'][$index]['outlet_id'];
    if ($revoke) {
        $state['users'][$index]['token'] = null;
    }
    saveState($state);

    respondSuccess(adminUserResource($state, $state['users'][$index]), 'Akun barista berhasil diperbarui');
}

if ($method === 'DELETE' && preg_match('#^/api/v1/admin/users/(\d+)$#', $path, $matches) === 1) {
    requireRole($state, ['admin']);

    $index = indexOfId($state['users'], (int) $matches[1]);
    if ($index === null || !empty($state['users'][$index]['deleted_at']) || $state['users'][$index]['role'] === 'admin') {
        respondError('RESOURCE_NOT_FOUND', 'User tidak ditemukan.', 404);
    }
    if ($state['users'][$index]['role'] === 'customer') {
        respondError('USER_NOT_MANAGEABLE', 'Akun customer tidak dapat dihapus.', 403);
    }

    $state['users'][$index]['deleted_at'] = serverTime();
    $state['users'][$index]['token'] = null;
    saveState($state);

    respondSuccess(null, 'Akun barista berhasil dihapus');
}

// ---------------------------------------------------------------------------
// 8. Manajemen Kategori — admin
// ---------------------------------------------------------------------------

function validateCategoryPayload(array $input, array $state, ?int $ignoreId = null): array
{
    $fields = [];
    $name = trim((string) ($input['name'] ?? ''));
    $slugInput = strtolower(trim((string) ($input['slug'] ?? '')));
    $slug = $slugInput === '' ? slugify($name) : $slugInput;
    $icon = $input['icon'] ?? null;
    $sortOrder = (array_key_exists('sort_order', $input) && $input['sort_order'] !== null && $input['sort_order'] !== '')
        ? filter_var($input['sort_order'], FILTER_VALIDATE_INT)
        : null;

    if ($name === '') {
        $fields['name'] = 'Nama kategori wajib diisi.';
    } elseif (textLength($name) > 100) {
        $fields['name'] = 'Nama kategori maksimal 100 karakter.';
    } else {
        foreach ($state['categories'] as $category) {
            if ((int) $category['id'] !== (int) $ignoreId && strtolower((string) $category['name']) === strtolower($name)) {
                $fields['name'] = 'Nama kategori sudah dipakai.';
                break;
            }
        }
    }

    if ($slug === '') {
        $fields['slug'] = 'Slug tidak valid.';
    } elseif (strlen($slug) > 100) {
        $fields['slug'] = 'Slug maksimal 100 karakter.';
    } elseif (preg_match('/^[a-z0-9]+(?:-[a-z0-9]+)*$/', $slug) !== 1) {
        $fields['slug'] = 'Slug hanya boleh huruf kecil, angka, dan tanda hubung.';
    } else {
        foreach ($state['categories'] as $category) {
            if ((int) $category['id'] !== (int) $ignoreId && (string) $category['slug'] === $slug) {
                $fields['slug'] = 'Slug sudah dipakai.';
                break;
            }
        }
    }

    if ($icon !== null && $icon !== '') {
        if (!is_string($icon) || textLength($icon) > 100) {
            $fields['icon'] = 'Icon maksimal 100 karakter.';
        }
    }

    if ($sortOrder === false || ($sortOrder !== null && $sortOrder < 0)) {
        $fields['sort_order'] = 'sort_order harus angka minimal 0.';
    }

    if ($fields !== []) {
        failFields($fields, 'Data kategori belum valid.');
    }

    return [
        'name' => $name,
        'slug' => $slug,
        'icon' => ($icon === null || $icon === '') ? null : (string) $icon,
        'sort_order' => $sortOrder,
    ];
}

if ($method === 'POST' && $path === '/api/v1/admin/categories') {
    requireRole($state, ['admin']);

    $data = validateCategoryPayload($body, $state);
    if ($data['sort_order'] === null) {
        $max = 0;
        foreach ($state['categories'] as $category) {
            $max = max($max, (int) ($category['sort_order'] ?? 0));
        }
        $data['sort_order'] = $max + 1;
    }

    $category = array_merge($data, [
        'id' => nextId($state['categories']),
        'deleted_at' => null,
    ]);
    $state['categories'][] = $category;
    saveState($state);

    respondSuccess(categoryResource($category), 'Kategori berhasil ditambahkan', 201);
}

if ($method === 'PUT' && preg_match('#^/api/v1/admin/categories/(\d+)$#', $path, $matches) === 1) {
    requireRole($state, ['admin']);

    $index = indexOfId($state['categories'], (int) $matches[1]);
    if ($index === null || !empty($state['categories'][$index]['deleted_at'])) {
        respondError('RESOURCE_NOT_FOUND', 'Kategori tidak ditemukan.', 404);
    }

    $data = validateCategoryPayload(array_merge($state['categories'][$index], $body), $state, (int) $matches[1]);
    if ($data['sort_order'] === null) {
        $data['sort_order'] = (int) ($state['categories'][$index]['sort_order'] ?? 0);
    }
    $state['categories'][$index] = array_merge($state['categories'][$index], $data);
    saveState($state);

    respondSuccess(categoryResource($state['categories'][$index]), 'Kategori berhasil diperbarui');
}

if ($method === 'DELETE' && preg_match('#^/api/v1/admin/categories/(\d+)$#', $path, $matches) === 1) {
    requireRole($state, ['admin']);

    $categoryId = (int) $matches[1];
    $index = indexOfId($state['categories'], $categoryId);
    if ($index === null || !empty($state['categories'][$index]['deleted_at'])) {
        respondError('RESOURCE_NOT_FOUND', 'Kategori tidak ditemukan.', 404);
    }

    $menuCount = count(array_filter(
        $state['menus'],
        static fn(array $m): bool => (int) $m['category_id'] === $categoryId && empty($m['deleted_at'])
    ));
    if ($menuCount > 0) {
        respondError('CATEGORY_IN_USE', 'Kategori masih dipakai menu aktif.', 422, ['menu_count' => $menuCount]);
    }

    $state['categories'][$index]['deleted_at'] = serverTime();
    saveState($state);

    respondSuccess(null, 'Kategori berhasil dihapus');
}

// ---------------------------------------------------------------------------
// 9. Master Menu — admin
// ---------------------------------------------------------------------------

function validateMenuPayload(array $input, array $state, ?int $ignoreId = null): array
{
    $fields = [];
    $categoryId = filter_var($input['category_id'] ?? null, FILTER_VALIDATE_INT);
    $code = strtoupper(trim((string) ($input['code'] ?? '')));
    $name = trim((string) ($input['name'] ?? ''));
    $description = $input['description'] ?? null;
    $imageUrl = $input['image_url'] ?? null;
    $basePrice = filter_var($input['base_price'] ?? null, FILTER_VALIDATE_INT);
    $isActive = parseBool($input['is_active'] ?? true);

    if ($categoryId === false || $categoryId < 1 || findCategory($state, (int) $categoryId) === null) {
        $fields['category_id'] = 'category_id wajib merujuk kategori yang ada.';
    }

    if ($code === '') {
        $fields['code'] = 'Kode menu wajib diisi.';
    } elseif (strlen($code) > 30) {
        $fields['code'] = 'Kode menu maksimal 30 karakter.';
    } else {
        foreach ($state['menus'] as $menu) {
            if ((int) $menu['id'] !== (int) $ignoreId && strtoupper((string) $menu['code']) === $code) {
                $fields['code'] = 'Kode menu sudah dipakai.';
                break;
            }
        }
    }

    if ($name === '') {
        $fields['name'] = 'Nama menu wajib diisi.';
    } elseif (textLength($name) > 120) {
        $fields['name'] = 'Nama menu maksimal 120 karakter.';
    }

    if ($description !== null && !is_string($description)) {
        $fields['description'] = 'description harus berupa teks.';
    }

    if ($imageUrl !== null && $imageUrl !== '') {
        if (!is_string($imageUrl) || filter_var($imageUrl, FILTER_VALIDATE_URL) === false) {
            $fields['image_url'] = 'image_url harus URL yang valid.';
        } elseif (textLength($imageUrl) > 255) {
            $fields['image_url'] = 'image_url maksimal 255 karakter.';
        }
    }

    if ($basePrice === false || $basePrice < 1000) {
        $fields['base_price'] = 'base_price minimal 1000 (rupiah penuh).';
    }

    if ($isActive === null) {
        $fields['is_active'] = 'is_active harus bernilai boolean.';
    }

    if ($fields !== []) {
        failFields($fields, 'Data menu belum valid.');
    }

    return [
        'category_id' => (int) $categoryId,
        'code' => $code,
        'name' => $name,
        'description' => ($description === null || $description === '') ? null : (string) $description,
        'image_url' => ($imageUrl === null || $imageUrl === '') ? null : (string) $imageUrl,
        'base_price' => (int) $basePrice,
        'is_active' => $isActive,
    ];
}

if ($method === 'POST' && $path === '/api/v1/admin/menus') {
    requireRole($state, ['admin']);

    $data = validateMenuPayload($body, $state);

    $menu = array_merge($data, [
        'id' => nextId($state['menus']),
        'deleted_at' => null,
    ]);
    $state['menus'][] = $menu;
    registerMenuForOutlets($state, (int) $menu['id']);
    saveState($state);

    respondSuccess(menuResource($menu, findCategory($state, (int) $menu['category_id'])), 'Menu berhasil ditambahkan', 201);
}

if ($method === 'PUT' && preg_match('#^/api/v1/admin/menus/(\d+)$#', $path, $matches) === 1) {
    requireRole($state, ['admin']);

    $index = indexOfId($state['menus'], (int) $matches[1]);
    if ($index === null || !empty($state['menus'][$index]['deleted_at'])) {
        respondError('RESOURCE_NOT_FOUND', 'Menu tidak ditemukan.', 404);
    }

    $data = validateMenuPayload(array_merge($state['menus'][$index], $body), $state, (int) $matches[1]);
    $state['menus'][$index] = array_merge($state['menus'][$index], $data);
    saveState($state);

    respondSuccess(menuResource($state['menus'][$index], findCategory($state, (int) $state['menus'][$index]['category_id'])), 'Menu berhasil diperbarui');
}

if ($method === 'DELETE' && preg_match('#^/api/v1/admin/menus/(\d+)$#', $path, $matches) === 1) {
    requireRole($state, ['admin']);

    $index = indexOfId($state['menus'], (int) $matches[1]);
    if ($index === null || !empty($state['menus'][$index]['deleted_at'])) {
        respondError('RESOURCE_NOT_FOUND', 'Menu tidak ditemukan.', 404);
    }

    $state['menus'][$index]['deleted_at'] = serverTime();
    saveState($state);

    respondSuccess(null, 'Menu berhasil dihapus');
}

// ---------------------------------------------------------------------------

respondError('RESOURCE_NOT_FOUND', "Endpoint {$method} {$path} tidak ditemukan di Mock API.", 404);
