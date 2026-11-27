<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Profile\UpdateProfilePasswordRequest;
use App\Http\Requests\Api\V1\Profile\UpdateProfilePhotoRequest;
use App\Http\Requests\Api\V1\Profile\UpdateProfileRequest;
use App\Http\Resources\Api\V1\UserResource;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;

class ProfileController extends Controller
{
    use ApiResponse;

    public function update(UpdateProfileRequest $request): JsonResponse
    {
        $user = $request->user();
        $user->update($request->validated());

        return $this->successResponse(new UserResource($user), 'Profil berhasil diperbarui');
    }

    public function uploadPhoto(UpdateProfilePhotoRequest $request): JsonResponse
    {
        $user = $request->user();

        if ($user->profile_photo_url) {
            $old = basename((string) $user->profile_photo_url);
            Storage::disk('public')->delete('profile-photos/' . $old);
        }

        $path = $request->file('photo')->store('profile-photos', 'public');
        $user->update(['profile_photo_url' => url('storage/' . $path)]);

        return $this->successResponse(new UserResource($user), 'Foto profil berhasil diperbarui');
    }

    public function deletePhoto(Request $request): JsonResponse
    {
        $user = $request->user();

        if ($user->profile_photo_url) {
            $old = basename((string) $user->profile_photo_url);
            Storage::disk('public')->delete('profile-photos/' . $old);
            $user->update(['profile_photo_url' => null]);
        }

        return $this->successResponse(new UserResource($user), 'Foto profil berhasil dihapus');
    }

    public function updatePassword(UpdateProfilePasswordRequest $request): JsonResponse
    {
        $user = $request->user();

        if (! Hash::check($request->input('current_password'), $user->password)) {
            return $this->errorResponse(
                'CURRENT_PASSWORD_INVALID',
                'Password lama salah.',
                422
            );
        }

        $user->tokens()
            ->where('id', '!=', $request->user()->currentAccessToken()?->id)
            ->delete();

        $user->update(['password' => $request->input('password')]);

        return $this->successResponse(null, 'Password berhasil diperbarui');
    }
}