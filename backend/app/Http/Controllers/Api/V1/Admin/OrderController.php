<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Admin\UpdateOrderStatusRequest;
use App\Http\Resources\Api\V1\OrderResource;
use App\Models\Order;
use App\Models\Outlet;
use App\Services\OrderService;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;

class OrderController extends Controller
{
    use ApiResponse;

    public function __construct(private readonly OrderService $orderService) {}

    public function index(Request $request, int $outletId): JsonResponse
    {
        $statusParam = $request->query('status');

        $statuses = $statusParam
            ? array_map('trim', explode(',', (string) $statusParam))
            : [Order::STATUS_MENUNGGU, Order::STATUS_DIPROSES, Order::STATUS_SIAP_DIAMBIL];

        $orders = Order::with(['customer', 'items'])
            ->queueForOutlet($outletId, $statuses)
            ->when(
                $request->query('date') === 'today',
                fn ($query) => $query->whereDate('pickup_date', Carbon::today('Asia/Jakarta'))
            )
            ->get();

        return $this->successResponse(
            OrderResource::collection($orders),
            'Antrean pesanan outlet berhasil dimuat'
        );
    }

    public function updateStatus(UpdateOrderStatusRequest $request, int $outletId, int $orderId): JsonResponse
    {
        $order = $this->orderService->transitionStatusByStaff(
            $request->user(),
            $outletId,
            $orderId,
            $request->validated('status'),
            $request->validated('cancel_reason')
        );

        return $this->successResponse(
            new OrderResource($order),
            'Status pesanan berhasil diperbarui'
        );
    }

    public function history(Request $request): JsonResponse
    {
        $user = $request->user();

        $outletId = $request->has('outlet_id') ? (int) $request->query('outlet_id') : null;

        if ($user->role === 'barista') {
            if ($outletId !== null && $outletId !== (int) $user->outlet_id) {
                return $this->errorResponse(
                    'OUTLET_MISMATCH',
                    'Barista hanya dapat mengakses outlet penugasannya.',
                    403,
                    ['outlet_id' => (int) $user->outlet_id]
                );
            }
            $outletId = $outletId ?? (int) $user->outlet_id;
        } elseif ($outletId !== null && ! Outlet::whereKey($outletId)->exists()) {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan.', 404);
        }

        $statuses = $request->filled('status')
            ? array_map('trim', explode(',', (string) $request->query('status')))
            : [Order::STATUS_SELESAI, Order::STATUS_DIBATALKAN];

        $allowed = [
            Order::STATUS_MENUNGGU,
            Order::STATUS_DIPROSES,
            Order::STATUS_SIAP_DIAMBIL,
            Order::STATUS_SELESAI,
            Order::STATUS_DIBATALKAN,
        ];

        if (array_diff($statuses, $allowed) !== []) {
            return $this->errorResponse('VALIDATION_ERROR', 'Salah satu nilai status tidak dikenal.', 422, [
                'allowed_statuses' => array_values($allowed),
            ]);
        }

        $dateFrom = $request->query('date_from');
        $dateTo = $request->query('date_to');
        if ($dateFrom !== null && $dateTo !== null && $dateTo < $dateFrom) {
            return $this->errorResponse('VALIDATION_ERROR', 'date_to harus lebih besar atau sama dengan date_from.', 422);
        }

        $search = trim((string) $request->query('search'));

        $orders = Order::query()
            ->with(['outlet', 'customer', 'items'])
            ->when($outletId !== null, fn ($q) => $q->where('outlet_id', $outletId))
            ->whereIn('status', $statuses)
            ->when($request->filled('date_from'), fn ($q) => $q->whereDate('pickup_date', '>=', $request->query('date_from')))
            ->when($request->filled('date_to'), fn ($q) => $q->whereDate('pickup_date', '<=', $request->query('date_to')))
            ->when(
                $search !== '',
                fn ($q) => $q->where(function ($q) use ($search) {
                    $q->where('pickup_code', 'like', '%' . strtoupper($search) . '%')
                        ->orWhereHas('customer', fn ($q) => $q
                            ->where('name', 'like', "%{$search}%")
                            ->orWhere('phone_number', 'like', "%{$search}%"));
                })
            )
            ->orderByDesc('created_at')
            ->paginate(min(max((int) $request->query('per_page', 15), 1), 100));

        return $this->successPaginated(OrderResource::collection($orders), 'Riwayat pesanan berhasil dimuat', $orders);
    }

    public function show(Request $request, int $orderId): JsonResponse
    {
        $order = Order::with(['outlet', 'customer', 'items', 'statusLogs.changedBy'])
            ->whereKey($orderId)
            ->first();

        if (! $order) {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
        }

        if ($request->user()->role === 'barista' && (int) $order->outlet_id !== (int) $request->user()->outlet_id) {
            return $this->errorResponse('OUTLET_MISMATCH', 'Barista hanya dapat mengakses outlet penugasannya.', 403);
        }

        return $this->successResponse(new OrderResource($order), 'Detail pesanan berhasil dimuat');
    }
}
