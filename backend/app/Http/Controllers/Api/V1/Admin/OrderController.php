<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Admin\UpdateOrderStatusRequest;
use App\Http\Resources\Api\V1\OrderResource;
use App\Models\Order;
use App\Services\OrderService;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;

class OrderController extends Controller
{
    use ApiResponse;

    public function __construct(private readonly OrderService $orderService)
    {
    }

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
}