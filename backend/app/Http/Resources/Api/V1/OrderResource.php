<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class OrderResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'pickup_code' => $this->pickup_code,
            'pickup_date' => $this->pickup_date?->toDateString(),
            'status' => $this->status,
            'total_amount' => $this->total_amount,
            'customer_note' => $this->customer_note,
            'cancel_reason' => $this->cancel_reason,
            'cancelled_at' => $this->cancelled_at?->timezone('Asia/Jakarta')->toIso8601String(),
            'created_at' => $this->created_at?->timezone('Asia/Jakarta')->toIso8601String(),
            'outlet' => new OutletResource($this->whenLoaded('outlet')),
            'customer' => new UserResource($this->whenLoaded('customer')),
            'items' => OrderItemResource::collection($this->whenLoaded('items')),
            'status_logs' => OrderStatusLogResource::collection($this->whenLoaded('statusLogs')),
        ];
    }
}
