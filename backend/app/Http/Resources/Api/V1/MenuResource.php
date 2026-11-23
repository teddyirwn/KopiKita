<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class MenuResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $isAvailable = true;

        if ($this->pivot && isset($this->pivot->is_available)) {
            $isAvailable = (bool) $this->pivot->is_available;
        } elseif ($this->relationLoaded('outletMenus') && $this->outletMenus->isNotEmpty()) {
            $isAvailable = (bool) $this->outletMenus->first()->is_available;
        }

        return [
            'id' => $this->id,
            'code' => $this->code,
            'name' => $this->name,
            'description' => $this->description,
            'image_url' => $this->image_url,
            'base_price' => $this->base_price,
            'is_available' => $isAvailable,
            'category' => new CategoryResource($this->whenLoaded('category')),
        ];
    }
}