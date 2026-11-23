<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Order\CancelOrderRequest;
use App\Http\Requests\Api\V1\Order\StoreOrderRequest;
use App\Http\Resources\Api\V1\OrderResource;
use App\Models\Order;
use App\Services\OrderService;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class OrderController extends Controller
{
    use ApiResponse;

    public function __construct(private readonly OrderService $orderService)
    {
    }

    public function index(Request $request): JsonResponse
    {
        $query = Order::with(['outlet', 'items'])
            ->where('customer_id', $request->user()->id)
            ->orderByDesc('created_at');

        if ($request->query('group') === 'active') {
            $query->whereIn('status', [
                Order::STATUS_MENUNGGU,
                Order::STATUS_DIPROSES,
                Order::STATUS_SIAP_DIAMBIL,
            ]);
        } elseif ($request->query('group') === 'history') {
            $query->whereIn('status', [
                Order::STATUS_SELESAI,
                Order::STATUS_DIBATALKAN,
            ]);
        }

        return $this->successResponse(
            OrderResource::collection($query->get()),
            'Daftar pesanan berhasil dimuat'
        );
    }

    public function store(StoreOrderRequest $request): JsonResponse
    {
        $order = $this->orderService->createOrder($request->user(), $request->validated());

        return $this->successResponse(
            new OrderResource($order),
            'Pesanan berhasil dibuat',
            201
        );
    }

    public function show(Request $request, int $orderId): JsonResponse
    {
        $order = Order::with(['outlet', 'items'])
            ->where('customer_id', $request->user()->id)
            ->find($orderId);

        if (!$order) {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'Pesanan tidak ditemukan.', 404);
        }

        return $this->successResponse(
            new OrderResource($order),
            'Detail pesanan berhasil dimuat'
        );
    }

    public function cancel(CancelOrderRequest $request, int $orderId): JsonResponse
    {
        $order = $this->orderService->cancelByCustomer(
            $request->user(),
            $orderId,
            $request->validated('cancel_reason')
        );

        return $this->successResponse(
            new OrderResource($order),
            'Pesanan berhasil dibatalkan'
        );
    }
}   