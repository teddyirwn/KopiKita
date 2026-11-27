<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Admin\AdminUserRequest;
use App\Http\Resources\Api\V1\AdminUserResource;
use App\Models\User;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class UserController extends Controller
{
    use ApiResponse;

    public function index(Request $request): JsonResponse
    {
        $search = trim((string) $request->query('search'));

        $users = User::query()
            ->with('outlet')
            ->where('role', '!=', 'admin')
            ->when($request->filled('role'), fn ($q) => $q->where('role', $request->query('role')))
            ->when($request->filled('outlet_id'), fn ($q) => $q->where('outlet_id', (int) $request->query('outlet_id')))
            ->when($request->query('is_active') !== null, fn ($q) => $q->where('is_active', filter_var($request->query('is_active'), FILTER_VALIDATE_BOOLEAN)))
            ->when($search !== '', fn ($q) => $q->where(function ($q) use ($search) {
                $q->where('name', 'like', "%{$search}%")
                    ->orWhere('email', 'like', "%{$search}%")
                    ->orWhere('phone_number', 'like', "%{$search}%");
            }))
            ->orderByDesc('created_at')
            ->paginate(min(max((int) $request->query('per_page', 15), 1), 100));

        return $this->successPaginated(AdminUserResource::collection($users), 'Daftar user berhasil dimuat', $users);
    }

    public function show(int $userId): JsonResponse
    {
        $user = User::with('outlet')->find($userId);

        if (! $user || $user->role === 'admin') {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'User tidak ditemukan.', 404);
        }

        return $this->successResponse(new AdminUserResource($user), 'Detail user berhasil dimuat');
    }

    public function store(AdminUserRequest $request): JsonResponse
    {
        $validated = $request->validated();

        if (! isset($validated['role'])) {
            $validated['role'] = 'barista';
        }
        $validated['is_active'] = $validated['is_active'] ?? true;

        $user = User::create($validated);
        $user->load('outlet');

        return $this->successResponse(new AdminUserResource($user), 'Akun barista berhasil dibuat', 201);
    }

    public function update(AdminUserRequest $request, int $userId): JsonResponse
    {
        $user = User::find($userId);

        if (! $user) {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'User tidak ditemukan.', 404);
        }

        if ($user->role === 'admin') {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'User tidak ditemukan.', 404);
        }

        if ($user->role === 'customer') {
            return $this->errorResponse('USER_NOT_MANAGEABLE', 'Akun customer hanya dapat dibaca.', 403);
        }

        $validated = $request->validated();

        if (isset($validated['password']) && $validated['password'] === '') {
            unset($validated['password']);
        }

        $oldOutletId = $user->outlet_id;
        $user->update($validated);

        // QA-19: revoke semua token jika password ganti, is_active=false, atau outlet berubah
        $revoke = isset($validated['password'])
            || isset($validated['is_active']) && $validated['is_active'] === false
            || isset($validated['outlet_id']) && (int) $validated['outlet_id'] !== (int) $oldOutletId;

        if ($revoke) {
            $user->tokens()->delete();
        }

        return $this->successResponse(new AdminUserResource($user->load('outlet')), 'Akun barista berhasil diperbarui');
    }

    public function destroy(int $userId): JsonResponse
    {
        $user = User::find($userId);

        if (! $user) {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'User tidak ditemukan.', 404);
        }

        if ($user->role === 'admin') {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'User tidak ditemukan.', 404);
        }

        if ($user->role === 'customer') {
            return $this->errorResponse('USER_NOT_MANAGEABLE', 'Akun customer tidak dapat dihapus.', 403);
        }

        $user->tokens()->delete();
        $user->delete();

        return $this->successResponse(null, 'Akun barista berhasil dihapus');
    }
}