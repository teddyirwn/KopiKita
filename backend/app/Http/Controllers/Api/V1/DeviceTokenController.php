<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\DeviceTokenRequest;
use App\Http\Resources\Api\V1\DeviceTokenResource;
use App\Models\UserDeviceToken;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DeviceTokenController extends Controller
{
    use ApiResponse;

    public function store(DeviceTokenRequest $request): JsonResponse
    {
        $validated = $request->validated();

        // Upsert berbasis token: perangkat yang sama dipakai akun lain otomatis dipindahkan.
        $deviceToken = UserDeviceToken::updateOrCreate(
            ['token' => $validated['token']],
            [
                'user_id' => $request->user()->id,
                'platform' => $validated['platform'],
                'last_used_at' => now(),
            ]
        );

        return $this->successResponse(new DeviceTokenResource($deviceToken), 'Device token berhasil didaftarkan');
    }

    public function destroy(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'token' => ['required', 'string', 'min:10', 'max:255'],
        ], [
            'token.required' => 'Token perangkat wajib diisi.',
            'token.min' => 'Token perangkat minimal 10 karakter.',
            'token.max' => 'Token perangkat maksimal 255 karakter.',
        ]);

        // Idempoten: hanya menghapus milik user aktif, request ulang tetap sukses.
        $request->user()->deviceTokens()
            ->where('token', trim((string) $validated['token']))
            ->delete();

        return $this->successResponse(null, 'Device token berhasil dihapus');
    }
}
