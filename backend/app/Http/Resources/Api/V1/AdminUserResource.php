<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AdminUserResource extends JsonResource
{
    /**
     * Transform the resource into an array.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'email' => $this->email,
            'phone_number' => $this->phone_number,
            'profile_photo_url' => $this->profile_photo_url,
            'role' => $this->role,
            'outlet_id' => $this->outlet_id,
            'is_active' => (bool) $this->is_active,
            'outlet' => $this->whenLoaded('outlet', fn () => $this->outlet ? [
                'id' => $this->outlet->id,
                'code' => $this->outlet->code,
                'name' => $this->outlet->name,
            ] : null),
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
