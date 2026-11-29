<?php

namespace App\Services;

use App\Exceptions\DomainException;
use App\Jobs\SendOrderStatusPush;
use App\Models\Menu;
use App\Models\Order;
use App\Models\OrderStatusLog;
use App\Models\Outlet;
use App\Models\OutletMenu;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;

class OrderService
{
    /** Alfabet kode pengambilan 6 karakter bebas karakter ambigu (BR-06). */
    private const PICKUP_CODE_CHARS = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

    /** Maksimal porsi per menu dalam satu pesanan (BR-03). */
    private const MAX_QTY_PER_MENU = 5;

    /** Maksimal pesanan aktif per pelanggan. */
    private const MAX_ACTIVE_ORDERS = 3;

    public function createOrder(User $customer, array $data): Order
    {
        $now = Carbon::now('Asia/Jakarta');

        // 1. BR-01: Pelanggan wajib memiliki phone_number
        if (empty($customer->phone_number)) {
            throw new DomainException(
                'PHONE_NUMBER_REQUIRED',
                'Nomor HP wajib terdaftar sebelum melakukan pemesanan.',
                422
            );
        }

        // 2. Validasi Outlet & BR-07: Jam operasional outlet
        $outlet = Outlet::active()->find($data['outlet_id']);
        if (! $outlet) {
            throw new DomainException('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan atau tidak aktif.', 404);
        }

        if (! $outlet->isOpenAt($now)) {
            throw new DomainException(
                'OUTLET_CLOSED',
                "Outlet {$outlet->name} sedang tutup. Jam operasional: {$outlet->open_time} - {$outlet->close_time} WIB.",
                422
            );
        }

        // 3. BR-06: Validasi tanggal pickup harus hari ini
        $pickupDate = isset($data['pickup_date'])
            ? Carbon::parse($data['pickup_date'], 'Asia/Jakarta')
            : $now;

        if (! $pickupDate->isSameDay($now)) {
            throw new DomainException(
                'PICKUP_DATE_INVALID',
                'Pesanan hanya dapat dibuat untuk pengambilan hari ini ('.$now->toDateString().').',
                422
            );
        }

        return DB::transaction(function () use ($customer, $outlet, $pickupDate, $data, $now) {
            // 4. Batas pesanan aktif dieksekusi DI DALAM transaksi dengan lock,
            //    mencegah dua request bersamaan sama-sama lolos pengecekan.
            Order::where('customer_id', $customer->id)
                ->whereIn('status', [
                    Order::STATUS_MENUNGGU,
                    Order::STATUS_DIPROSES,
                    Order::STATUS_SIAP_DIAMBIL,
                ])
                ->lockForUpdate()
                ->get();

            $activeCount = Order::where('customer_id', $customer->id)
                ->whereIn('status', [
                    Order::STATUS_MENUNGGU,
                    Order::STATUS_DIPROSES,
                    Order::STATUS_SIAP_DIAMBIL,
                ])
                ->count();

            if ($activeCount >= self::MAX_ACTIVE_ORDERS) {
                throw new DomainException(
                    'ACTIVE_ORDER_LIMIT_REACHED',
                    'Anda masih memiliki '.self::MAX_ACTIVE_ORDERS.' pesanan aktif. Selesaikan pesanan sebelumnya terlebih dahulu.',
                    422
                );
            }

            // 5. BR-03: Agregasi item duplikat berdasarkan menu_id, lalu validasi 1-5 porsi per menu
            $aggregated = [];
            foreach ($data['items'] as $item) {
                $menuId = (int) $item['menu_id'];
                $aggregated[$menuId] = ($aggregated[$menuId] ?? 0) + (int) $item['quantity'];
            }

            $totalAmount = 0;
            $preparedItems = [];

            foreach ($aggregated as $menuId => $quantity) {
                if ($quantity > self::MAX_QTY_PER_MENU) {
                    throw new DomainException(
                        'MAX_QUANTITY_EXCEEDED',
                        'Maksimal '.self::MAX_QTY_PER_MENU.' porsi per menu dalam satu pesanan.',
                        422,
                        [
                            'violations' => [
                                [
                                    'menu_id' => $menuId,
                                    'requested_quantity' => $quantity,
                                    'max_allowed' => self::MAX_QTY_PER_MENU,
                                ],
                            ],
                        ]
                    );
                }

                $menu = Menu::active()->find($menuId);
                if (! $menu) {
                    throw new DomainException(
                        'MENU_UNAVAILABLE',
                        "Menu dengan ID #{$menuId} tidak tersedia.",
                        422
                    );
                }

                // 6. BR-04: Cek ketersediaan menu pada outlet yang dipilih
                $outletMenu = OutletMenu::where('outlet_id', $outlet->id)
                    ->where('menu_id', $menu->id)
                    ->first();

                if (! $outletMenu || ! $outletMenu->is_available) {
                    throw new DomainException(
                        'MENU_UNAVAILABLE',
                        "Menu '{$menu->name}' sedang habis di {$outlet->name}.",
                        422
                    );
                }

                // 7. BR-05: Snapshot nama dan harga menu saat checkout
                $lineSubtotal = $menu->base_price * $quantity;
                $totalAmount += $lineSubtotal;

                $preparedItems[] = [
                    'menu_id' => $menu->id,
                    'menu_name_snapshot' => $menu->name,
                    'unit_price_snapshot' => $menu->base_price,
                    'quantity' => $quantity,
                    'subtotal' => $lineSubtotal,
                ];
            }

            // 8. BR-06: pickup_code 6 karakter acak bebas-ambigu dengan retry
            //    saat tabrakan unique (pickup_date, pickup_code) -> hindari HTTP 500.
            $order = $this->createOrderWithUniquePickupCode($customer, $outlet, $pickupDate, $totalAmount, $data);

            foreach ($preparedItems as $preparedItem) {
                $order->items()->create($preparedItem);
            }

            OrderStatusLog::create([
                'order_id' => $order->id,
                'from_status' => null,
                'to_status' => Order::STATUS_MENUNGGU,
                'changed_by_user_id' => $customer->id,
                'changed_at' => $now,
            ]);

            return $order->load(['outlet', 'items']);
        });
    }

    private function createOrderWithUniquePickupCode(
        User $customer,
        Outlet $outlet,
        Carbon $pickupDate,
        int $totalAmount,
        array $data
    ): Order {
        $pickupDateStr = $pickupDate->toDateString();

        for ($attempt = 0; $attempt < 100; $attempt++) {
            $pickupCode = $this->randomPickupCode();

            try {
                return Order::create([
                    'outlet_id' => $outlet->id,
                    'customer_id' => $customer->id,
                    'pickup_code' => $pickupCode,
                    'pickup_date' => $pickupDateStr,
                    'status' => Order::STATUS_MENUNGGU,
                    'total_amount' => $totalAmount,
                    'customer_note' => $data['customer_note'] ?? null,
                ]);
            } catch (QueryException $e) {
                // Tabrakan unique (pickup_date, pickup_code): coba kode lain.
                if (! $this->isUniqueViolation($e)) {
                    throw $e;
                }
            }
        }

        throw new DomainException(
            'PICKUP_CODE_EXHAUSTED',
            'Gagal membuat kode pengambilan unik. Silakan coba lagi.',
            500
        );
    }

    private function randomPickupCode(): string
    {
        $max = strlen(self::PICKUP_CODE_CHARS) - 1;
        $code = '';
        for ($i = 0; $i < 6; $i++) {
            $code .= self::PICKUP_CODE_CHARS[random_int(0, $max)];
        }

        return $code;
    }

    private function isUniqueViolation(QueryException $e): bool
    {
        $info = $e->errorInfo ?? [];
        $sqlState = (string) ($info[0] ?? '');
        $driverCode = (int) ($info[1] ?? 0);

        return $sqlState === '23000' || $driverCode === 1062 || $driverCode === 19;
    }

    public function cancelByCustomer(User $customer, int $orderId, string $reason): Order
    {
        return DB::transaction(function () use ($customer, $orderId, $reason) {
            $order = Order::where('id', $orderId)
                ->where('customer_id', $customer->id)
                ->lockForUpdate()
                ->first();

            if (! $order) {
                throw new DomainException('RESOURCE_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
            }

            // BR-01: Pelanggan hanya dapat membatalkan pesanan jika status masih MENUNGGU
            if ($order->status !== Order::STATUS_MENUNGGU) {
                throw new DomainException(
                    'ORDER_CANNOT_BE_CANCELLED',
                    "Pesanan tidak dapat dibatalkan karena status saat ini sudah '{$order->status}'.",
                    422,
                    [
                        'current_status' => $order->status,
                        'allowed_status_for_cancel' => Order::STATUS_MENUNGGU,
                    ]
                );
            }

            $now = Carbon::now('Asia/Jakarta');

            $order->update([
                'status' => Order::STATUS_DIBATALKAN,
                'cancel_reason' => $reason,
                'cancelled_at' => $now,
            ]);

            OrderStatusLog::create([
                'order_id' => $order->id,
                'from_status' => Order::STATUS_MENUNGGU,
                'to_status' => Order::STATUS_DIBATALKAN,
                'changed_by_user_id' => $customer->id,
                'changed_at' => $now,
            ]);

            return $order->load(['outlet', 'items']);
        });
    }

    public function transitionStatusByStaff(
        User $staff,
        int $outletId,
        int $orderId,
        string $nextStatus,
        ?string $cancelReason = null
    ): Order {
        return DB::transaction(function () use ($staff, $outletId, $orderId, $nextStatus, $cancelReason) {
            $order = Order::where('id', $orderId)
                ->where('outlet_id', $outletId)
                ->lockForUpdate()
                ->first();

            if (! $order) {
                throw new DomainException('RESOURCE_NOT_FOUND', 'Pesanan tidak ditemukan pada outlet ini.', 404);
            }

            $currentStatus = $order->status;

            // BR-01: pembatalan hanya boleh dari status MENUNGGU. Upaya membatalkan
            // dari status DIPROSES/SIAP_DIAMBIL/SELESAI dibalas ORDER_CANNOT_BE_CANCELLED
            // (bukan INVALID_STATUS_TRANSITION). DIBATALKAN->DIBATALKAN tetap INVALID_STATUS_TRANSITION.
            if ($nextStatus === Order::STATUS_DIBATALKAN
                && $currentStatus !== Order::STATUS_MENUNGGU
                && $currentStatus !== Order::STATUS_DIBATALKAN) {
                throw new DomainException(
                    'ORDER_CANNOT_BE_CANCELLED',
                    "Pesanan sudah {$currentStatus} dan tidak dapat dibatalkan.",
                    422,
                    [
                        'current_status' => $currentStatus,
                        'allowed_status_for_cancel' => Order::STATUS_MENUNGGU,
                    ]
                );
            }

            $allowedTransitions = [
                Order::STATUS_MENUNGGU => [Order::STATUS_DIPROSES, Order::STATUS_DIBATALKAN],
                Order::STATUS_DIPROSES => [Order::STATUS_SIAP_DIAMBIL],
                Order::STATUS_SIAP_DIAMBIL => [Order::STATUS_SELESAI],
                Order::STATUS_SELESAI => [],
                Order::STATUS_DIBATALKAN => [],
            ];

            if (! in_array($nextStatus, $allowedTransitions[$currentStatus] ?? [], true)) {
                throw new DomainException(
                    'INVALID_STATUS_TRANSITION',
                    "Transisi status dari '{$currentStatus}' ke '{$nextStatus}' tidak diizinkan.",
                    422
                );
            }

            $now = Carbon::now('Asia/Jakarta');

            $updatePayload = [
                'status' => $nextStatus,
            ];

            if ($nextStatus === Order::STATUS_DIBATALKAN) {
                $updatePayload['cancel_reason'] = $cancelReason;
                $updatePayload['cancelled_at'] = $now;
            }

            $order->update($updatePayload);

            OrderStatusLog::create([
                'order_id' => $order->id,
                'from_status' => $currentStatus,
                'to_status' => $nextStatus,
                'changed_by_user_id' => $staff->id,
                'changed_at' => $now,
            ]);

            // BR-10: push hanya untuk transisi oleh staf DIPROSES→SIAP_DIAMBIL dan
            // MENUNGGU→DIBATALKAN. afterCommit() mencegah dispatch saat transaksi rollback;
            // state machine + lockForUpdate menjamin sekali per event.
            if (
                ($currentStatus === Order::STATUS_DIPROSES && $nextStatus === Order::STATUS_SIAP_DIAMBIL)
                || ($currentStatus === Order::STATUS_MENUNGGU && $nextStatus === Order::STATUS_DIBATALKAN)
            ) {
                SendOrderStatusPush::dispatch($order->id, $nextStatus)->afterCommit();
            }

            return $order->load(['outlet', 'customer', 'items']);
        });
    }
}
