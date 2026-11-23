<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class OutletResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'code' => $this->code,
            'name' => $this->name,
            'location_detail' => $this->location_detail,
            'open_time' => $this->open_time,
            'close_time' => $this->close_time,
            'is_active' => $this->isOpenAt(now('Asia/Jakarta')),
        ];
    }
}