<?php
// Jalankan di terminal: php -S 0.0.0.0:4010 mock-api/server.php

date_default_timezone_set('Asia/Jakarta');

header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, PUT, PATCH, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Authorization, Accept, X-Mock-Scenario');
header('Content-Type: application/json; charset=utf-8');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit;
}

$method = $_SERVER['REQUEST_METHOD'];
$path = parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH);
$body = json_decode(file_get_contents('php://input'), true) ?? [];
$scenario = $_SERVER['HTTP_X_MOCK_SCENARIO'] ?? '';

function serverTime(): string {
    return date('c');
}

function respondSuccess($data, string $message = 'OK', int $status = 200): void {
    http_response_code($status);
    echo json_encode([
        'success' => true,
        'message' => $message,
        'meta' => ['server_time' => serverTime()],
        'data' => $data,
    ], JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES);
    exit;
}

function respondError(string $code, string $message, int $status = 422, array $details = []): void {
    http_response_code($status);
    $err = ['code' => $code, 'message' => $message];
    if (!empty($details)) {
        $err['details'] = $details;
    }
    echo json_encode([
        'success' => false,
        'error' => $err,
    ], JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES);
    exit;
}

// Simulasi Skenario Error via Header X-Mock-Scenario
if ($scenario === 'OUTLET_CLOSED') {
    respondError('OUTLET_CLOSED', 'Outlet tutup. Pemesanan hanya diterima pukul 07.00–17.00 WIB.', 422, [
        'server_time' => serverTime(),
        'open_time' => '07:00:00',
        'close_time' => '17:00:00',
    ]);
}
if ($scenario === 'MENU_UNAVAILABLE') {
    respondError('MENU_UNAVAILABLE', 'Sebagian menu pada pesanan Anda sedang habis di outlet ini.', 422, [
        'unavailable_menus' => [['menu_id' => 10, 'name' => 'Butter Croissant']],
    ]);
}
if ($scenario === 'MAX_QUANTITY_EXCEEDED') {
    respondError('MAX_QUANTITY_EXCEEDED', 'Maksimal 5 porsi per menu dalam satu pesanan.', 422, [
        'violations' => [['menu_id' => 1, 'requested_quantity' => 6, 'max_allowed' => 5]],
    ]);
}
if ($scenario === 'ORDER_CANNOT_BE_CANCELLED') {
    respondError('ORDER_CANNOT_BE_CANCELLED', 'Pesanan sudah DIPROSES oleh barista dan tidak dapat dibatalkan.', 422, [
        'current_status' => 'DIPROSES',
        'allowed_status_for_cancel' => 'MENUNGGU',
    ]);
}
if ($scenario === 'INVALID_STATUS_TRANSITION') {
    respondError('INVALID_STATUS_TRANSITION', 'Transisi status tidak diizinkan.', 422);
}

// Inisialisasi State Fixture (3 Outlet, 4 Kategori + icon, 12 Menu + image_url)
$stateFile = __DIR__ . '/state.json';
if (!file_exists($stateFile)) {
    $initialState = [
        'outlets' => [
            ['id' => 1, 'code' => 'OUT-01', 'name' => 'KopiKita Sudirman Plaza', 'location_detail' => 'Lobby Utara, Gedung Sudirman Plaza', 'open_time' => '07:00:00', 'close_time' => '17:00:00', 'is_open_now' => true],
            ['id' => 2, 'code' => 'OUT-02', 'name' => 'KopiKita Kuningan Tower', 'location_detail' => 'Lt. 2 Food Promenade, Menara Kuningan', 'open_time' => '07:00:00', 'close_time' => '17:00:00', 'is_open_now' => true],
            ['id' => 3, 'code' => 'OUT-03', 'name' => 'KopiKita SCBD Hub', 'location_detail' => 'Lt. Mezzanine, Gedung SCBD Office Hub', 'open_time' => '07:00:00', 'close_time' => '17:00:00', 'is_open_now' => true],
        ],
        'categories' => [
            ['id' => 1, 'slug' => 'kopi-susu', 'name' => 'Kopi Susu', 'icon' => 'coffee', 'sort_order' => 1],
            ['id' => 2, 'slug' => 'kopi-klasik', 'name' => 'Kopi Klasik', 'icon' => 'coffee-bean', 'sort_order' => 2],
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
                'status' => 'MENUNGGU',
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
    file_put_contents($stateFile, json_encode($initialState, JSON_PRETTY_PRINT));
}

$state = json_decode(file_get_contents($stateFile), true);
$saveState = fn() => file_put_contents($stateFile, json_encode($state, JSON_PRETTY_PRINT));

// 1. Auth
if ($method === 'POST' && $path === '/api/v1/auth/register') {
    if (empty($body['phone_number'])) respondError('VALIDATION_ERROR', 'Nomor HP wajib diisi.', 422);
    respondSuccess([
        'token' => 'mock_token_customer_' . rand(100, 999),
        'user' => ['id' => 1, 'name' => $body['name'] ?? 'Pelanggan Baru', 'email' => $body['email'] ?? 'user@kopikita.test', 'phone_number' => $body['phone_number'], 'role' => 'customer', 'outlet_id' => null],
    ], 'Registrasi berhasil', 201);
}
if ($method === 'POST' && $path === '/api/v1/auth/login') {
    $email = $body['email'] ?? 'customer1@kopikita.test';
    $user = ['id' => 1, 'name' => 'Budi Santoso', 'email' => $email, 'phone_number' => '081234567890', 'role' => 'customer', 'outlet_id' => null];
    if (str_contains($email, 'barista.kuningan')) $user = ['id' => 3, 'name' => 'Barista Kuningan', 'email' => $email, 'phone_number' => null, 'role' => 'barista', 'outlet_id' => 2];
    elseif (str_contains($email, 'barista')) $user = ['id' => 2, 'name' => 'Barista Sudirman', 'email' => $email, 'phone_number' => null, 'role' => 'barista', 'outlet_id' => 1];
    elseif (str_contains($email, 'admin')) $user = ['id' => 4, 'name' => 'Admin KopiKita', 'email' => $email, 'phone_number' => null, 'role' => 'admin', 'outlet_id' => null];
    respondSuccess(['token' => 'mock_sanctum_token_' . $user['role'], 'user' => $user], 'Login berhasil');
}
if ($method === 'POST' && $path === '/api/v1/auth/logout') respondSuccess(null, 'Logout berhasil');
if ($method === 'GET' && $path === '/api/v1/auth/me') respondSuccess(['id' => 1, 'name' => 'Budi Santoso', 'email' => 'customer1@kopikita.test', 'phone_number' => '081234567890', 'role' => 'customer', 'outlet_id' => null]);

// 2. Katalog
if ($method === 'GET' && $path === '/api/v1/outlets') respondSuccess($state['outlets'], 'Daftar outlet berhasil dimuat');
if ($method === 'GET' && $path === '/api/v1/categories') respondSuccess($state['categories'], 'Daftar kategori berhasil dimuat');
if ($method === 'GET' && preg_match('#^/api/v1/outlets/(\d+)/menus$#', $path, $m)) {
    $outletId = (int) $m[1];
    $outlet = array_values(array_filter($state['outlets'], fn($o) => $o['id'] === $outletId))[0] ?? null;
    if (!$outlet) respondError('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan', 404);

    $catMap = array_column($state['categories'], null, 'id');
    $categoryIdFilter = isset($_GET['category_id']) ? (int) $_GET['category_id'] : null;
    $searchFilter = isset($_GET['search']) ? strtolower(trim($_GET['search'])) : '';

    $menus = [];
    foreach ($state['menus'] as $menu) {
        if ($categoryIdFilter && $menu['category_id'] !== $categoryIdFilter) continue;
        if ($searchFilter && !str_contains(strtolower($menu['name']), $searchFilter)) continue;

        $menus[] = [
            'id' => $menu['id'],
            'code' => $menu['code'],
            'name' => $menu['name'],
            'description' => $menu['description'],
            'image_url' => $menu['image_url'],
            'base_price' => $menu['base_price'],
            'is_available' => !isset($state['unavailable']["{$outletId}_{$menu['id']}"]),
            'category' => $catMap[$menu['category_id']],
        ];
    }
    respondSuccess(['outlet' => $outlet, 'menus' => $menus], 'Katalog menu outlet berhasil dimuat');
}

// 3. Pesanan Pelanggan
if ($method === 'GET' && $path === '/api/v1/orders') {
    $scope = $_GET['scope'] ?? '';
    $orders = $state['orders'];
    if ($scope === 'active') $orders = array_values(array_filter($orders, fn($o) => in_array($o['status'], ['MENUNGGU', 'DIPROSES', 'SIAP_DIAMBIL'])));
    elseif ($scope === 'history') $orders = array_values(array_filter($orders, fn($o) => in_array($o['status'], ['SELESAI', 'DIBATALKAN'])));
    respondSuccess($orders, 'Daftar pesanan dimuat');
}

if ($method === 'POST' && $path === '/api/v1/orders') {
    $outletId = (int) ($body['outlet_id'] ?? 1);
    $outlet = array_values(array_filter($state['outlets'], fn($o) => $o['id'] === $outletId))[0] ?? null;
    if (!$outlet) respondError('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan', 404);

    $qtyByMenu = [];
    foreach (($body['items'] ?? []) as $item) {
        $mid = (int) $item['menu_id'];
        $qtyByMenu[$mid] = ($qtyByMenu[$mid] ?? 0) + (int) $item['quantity'];
    }

    $menuMap = array_column($state['menus'], null, 'id');
    $orderItems = [];
    $totalAmount = 0;

    foreach ($qtyByMenu as $mid => $qty) {
        if ($qty < 1 || $qty > 5) {
            respondError('MAX_QUANTITY_EXCEEDED', 'Maksimal 5 porsi per menu dalam satu pesanan.', 422, [
                'violations' => [['menu_id' => $mid, 'requested_quantity' => $qty, 'max_allowed' => 5]],
            ]);
        }
        if (isset($state['unavailable']["{$outletId}_{$mid}"])) {
            respondError('MENU_UNAVAILABLE', 'Sebagian menu pada pesanan Anda sedang habis di outlet ini.', 422, [
                'unavailable_menus' => [['menu_id' => $mid, 'name' => $menuMap[$mid]['name'] ?? 'Menu']],
            ]);
        }
        $menu = $menuMap[$mid];
        $subtotal = $menu['base_price'] * $qty;
        $totalAmount += $subtotal;
        $orderItems[] = [
            'menu_id' => $mid,
            'menu_name_snapshot' => $menu['name'],
            'unit_price_snapshot' => $menu['base_price'],
            'quantity' => $qty,
            'subtotal' => $subtotal,
        ];
    }

    $chars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    $pickupCode = '';
    for ($i = 0; $i < 6; $i++) $pickupCode .= $chars[random_int(0, strlen($chars) - 1)];

    $newOrder = [
        'id' => count($state['orders']) + 101,
        'outlet_id' => $outletId,
        'outlet' => ['id' => $outlet['id'], 'code' => $outlet['code'], 'name' => $outlet['name']],
        'pickup_code' => $pickupCode,
        'pickup_date' => date('Y-m-d'),
        'status' => 'MENUNGGU',
        'total_amount' => $totalAmount,
        'customer_note' => $body['customer_note'] ?? null,
        'created_at' => serverTime(),
        'customer' => ['id' => 1, 'name' => 'Budi Santoso', 'phone_number' => '081234567890'],
        'items' => $orderItems,
    ];

    $state['orders'][] = $newOrder;
    $saveState();
    respondSuccess($newOrder, 'Pesanan berhasil dibuat', 201);
}

if ($method === 'GET' && preg_match('#^/api/v1/orders/(\d+)$#', $path, $m)) {
    foreach ($state['orders'] as $order) {
        if ($order['id'] === (int) $m[1]) respondSuccess($order, 'Detail pesanan dimuat');
    }
    respondError('RESOURCE_NOT_FOUND', 'Pesanan tidak ditemukan', 404);
}

if ($method === 'POST' && preg_match('#^/api/v1/orders/(\d+)/cancel$#', $path, $m)) {
    foreach ($state['orders'] as &$order) {
        if ($order['id'] === (int) $m[1]) {
            if ($order['status'] !== 'MENUNGGU') respondError('ORDER_CANNOT_BE_CANCELLED', "Pesanan sudah {$order['status']} dan tidak dapat dibatalkan.", 422);
            $order['status'] = 'DIBATALKAN';
            $order['cancel_reason'] = $body['reason'] ?? 'Dibatalkan pelanggan';
            $order['cancelled_at'] = serverTime();
            $saveState();
            respondSuccess($order, 'Pesanan berhasil dibatalkan');
        }
    }
    respondError('RESOURCE_NOT_FOUND', 'Pesanan tidak ditemukan', 404);
}

// 4. Operasional Web Barista / Admin
if ($method === 'GET' && preg_match('#^/api/v1/admin/outlets/(\d+)/orders$#', $path, $m)) {
    $outletId = (int) $m[1];
    $statusFilter = $_GET['status'] ?? '';
    $codeFilter = strtoupper(trim($_GET['pickup_code'] ?? ''));

    $filtered = array_values(array_filter($state['orders'], function ($o) use ($outletId, $statusFilter, $codeFilter) {
        if ($o['outlet_id'] !== $outletId) return false;
        if ($statusFilter && $o['status'] !== $statusFilter) return false;
        if ($codeFilter && !str_contains($o['pickup_code'], $codeFilter)) return false;
        return true;
    }));
    respondSuccess($filtered, 'Daftar antrean pesanan outlet berhasil dimuat');
}

if ($method === 'PATCH' && preg_match('#^/api/v1/admin/orders/(\d+)/status$#', $path, $m)) {
    $targetStatus = $body['status'] ?? '';
    $allowed = [
        'MENUNGGU' => ['DIPROSES', 'DIBATALKAN'],
        'DIPROSES' => ['SIAP_DIAMBIL'],
        'SIAP_DIAMBIL' => ['SELESAI'],
    ];

    foreach ($state['orders'] as &$order) {
        if ($order['id'] === (int) $m[1]) {
            $curr = $order['status'];
            if (!in_array($targetStatus, $allowed[$curr] ?? [])) respondError('INVALID_STATUS_TRANSITION', "Transisi status dari {$curr} ke {$targetStatus} tidak diizinkan.", 422);
            $order['status'] = $targetStatus;
            $saveState();
            respondSuccess(['id' => $order['id'], 'pickup_code' => $order['pickup_code'], 'previous_status' => $curr, 'status' => $targetStatus], "Status pesanan diperbarui ke {$targetStatus}");
        }
    }
    respondError('RESOURCE_NOT_FOUND', 'Pesanan tidak ditemukan', 404);
}

if ($method === 'PATCH' && preg_match('#^/api/v1/admin/outlets/(\d+)/menus/(\d+)/availability$#', $path, $m)) {
    $outletId = (int) $m[1];
    $menuId = (int) $m[2];
    $isAvailable = (bool) ($body['is_available'] ?? true);

    if ($isAvailable) unset($state['unavailable']["{$outletId}_{$menuId}"]);
    else $state['unavailable']["{$outletId}_{$menuId}"] = true;
    $saveState();
    respondSuccess(['outlet_id' => $outletId, 'menu_id' => $menuId, 'is_available' => $isAvailable], 'Ketersediaan menu diperbarui');
}

respondError('RESOURCE_NOT_FOUND', "Endpoint {$method} {$path} tidak ditemukan di Mock API.", 404);