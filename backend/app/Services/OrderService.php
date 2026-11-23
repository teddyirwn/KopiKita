<?php

namespace App\Services;

use App\Exceptions\DomainException;
use App\Models\Menu;
use App\Models\Order;
use App\Models\OrderStatusLog;
use App\Models\Outlet;
use App\Models\OutletMenu;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Support\Facades\DB;

class OrderService
{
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

        // 2. Maksimal 3 pesanan aktif per pelanggan (MENUNGGU / DIPROSES / SIAP_DIAMBIL)
        $activeCount = Order::where('customer_id', $customer->id)
            ->whereIn('status', [
                Order::STATUS_MENUNGGU,
                Order::STATUS_DIPROSES,
                Order::STATUS_SIAP_DIAMBIL,
            ])
            ->count();

        if ($activeCount >= 3) {
            throw new DomainException(
                'ACTIVE_ORDER_LIMIT_REACHED',
                'Anda masih memiliki 3 pesanan aktif. Selesaikan pesanan sebelumnya terlebih dahulu.',
                422
            );
        }

        // 3. Validasi Outlet & BR-07: Jam operasional outlet
        $outlet = Outlet::active()->find($data['outlet_id']);
        if (!$outlet) {
            throw new DomainException('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan atau tidak aktif.', 404);
        }

        if (!$outlet->isOpenAt($now)) {
            throw new DomainException(
                'OUTLET_CLOSED',
                "Outlet {$outlet->name} sedang tutup. Jam operasional: {$outlet->open_time} - {$outlet->close_time} WIB.",
                422
            );
        }

        // 4. BR-06: Validasi tanggal pickup harus hari ini
        $pickupDate = isset($data['pickup_date'])
            ? Carbon::parse($data['pickup_date'], 'Asia/Jakarta')
            : $now;

        if (!$pickupDate->isSameDay($now)) {
            throw new DomainException(
                'PICKUP_DATE_INVALID',
                'Pesanan hanya dapat dibuat untuk pengambilan hari ini (' . $now->toDateString() . ').',
                422
            );
        }

        return DB::transaction(function () use ($customer, $outlet, $pickupDate, $data, $now) {
            $totalAmount = 0;
            $preparedItems = [];

            foreach ($data['items'] as $item) {
                $menu = Menu::active()->find($item['menu_id']);
                if (!$menu) {
                    throw new DomainException(
                        'MENU_UNAVAILABLE',
                        "Menu dengan ID #{$item['menu_id']} tidak tersedia.",
                        422
                    );
                }

                // 5. BR-04: Cek ketersediaan menu pada outlet yang dipilih
                $outletMenu = OutletMenu::where('outlet_id', $outlet->id)
                    ->where('menu_id', $menu->id)
                    ->first();

                if (!$outletMenu || !$outletMenu->is_available) {
                    throw new DomainException(
                        'MENU_UNAVAILABLE',
                        "Menu '{$menu->name}' sedang habis di {$outlet->name}.",
                        422
                    );
                }

                // 6. BR-05: Snapshot nama dan harga menu saat checkout
                $quantity = (int) $item['quantity'];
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

            // Generate pickup_code unik per outlet & tanggal (contoh: KK-001) dengan lockForUpdate
            $todayOutletCount = Order::where('outlet_id', $outlet->id)
                ->whereDate('pickup_date', $pickupDate->toDateString())
                ->lockForUpdate()
                ->count();

            $pickupCode = sprintf('KK-%03d', $todayOutletCount + 1);

            $order = Order::create([
                'outlet_id' => $outlet->id,
                'customer_id' => $customer->id,
                'pickup_code' => $pickupCode,
                'pickup_date' => $pickupDate->toDateString(),
                'status' => Order::STATUS_MENUNGGU,
                'total_amount' => $totalAmount,
                'customer_note' => $data['customer_note'] ?? null,
            ]);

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

    public function cancelByCustomer(User $customer, int $orderId, string $reason): Order
    {
        return DB::transaction(function () use ($customer, $orderId, $reason) {
            $order = Order::where('id', $orderId)
                ->where('customer_id', $customer->id)
                ->lockForUpdate()
                ->first();

            if (!$order) {
                throw new DomainException('RESOURCE_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
            }

            // BR-03: Pelanggan hanya dapat membatalkan pesanan jika status masih MENUNGGU
            if ($order->status !== Order::STATUS_MENUNGGU) {
                throw new DomainException(
                    'ORDER_CANNOT_BE_CANCELLED',
                    "Pesanan tidak dapat dibatalkan karena status saat ini sudah '{$order->status}'.",
                    422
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

            if (!$order) {
                throw new DomainException('RESOURCE_NOT_FOUND', 'Pesanan tidak ditemukan pada outlet ini.', 404);
            }

            $currentStatus = $order->status;

            $allowedTransitions = [
                Order::STATUS_MENUNGGU     => [Order::STATUS_DIPROSES, Order::STATUS_DIBATALKAN],
                Order::STATUS_DIPROSES     => [Order::STATUS_SIAP_DIAMBIL, Order::STATUS_DIBATALKAN],
                Order::STATUS_SIAP_DIAMBIL => [Order::STATUS_SELESAI],
                Order::STATUS_SELESAI      => [],
                Order::STATUS_DIBATALKAN   => [],
            ];

            if (!in_array($nextStatus, $allowedTransitions[$currentStatus] ?? [], true)) {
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

            return $order->load(['outlet', 'customer', 'items']);
        });
    }
}