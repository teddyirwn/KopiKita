<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class OrderItemResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'menu_id' => $this->menu_id,
            'menu_name' => $this->menu_name_snapshot,
            'unit_price' => $this->unit_price_snapshot,
            'quantity' => $this->quantity,
            'subtotal' => $this->subtotal,
        ];
    }
}