<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Admin\OutletRequest;
use App\Http\Resources\Api\V1\AdminOutletResource;
use App\Models\Menu;
use App\Models\Order;
use App\Models\Outlet;
use App\Models\OutletMenu;
use App\Models\User;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;


class OutletController extends Controller
{
    use ApiResponse;

    public function index(Request $request): JsonResponse
    {
        $search = trim((string) $request->query('search'));
        $isActive = $request->query('is_active') !== null
            ? filter_var($request->query('is_active'), FILTER_VALIDATE_BOOLEAN)
            : null;

        $outlets = Outlet::query()
            ->when($search !== '', fn ($q) => $q->where(function ($q) use ($search) {
                $q->where('name', 'like', "%{$search}%")
                    ->orWhere('code', 'like', "%{$search}%");
            }))
            ->when($isActive !== null, fn ($q) => $q->where('is_active', $isActive))
            ->orderBy('id')
            ->paginate(
                min(max((int) $request->query('per_page', 15), 1), 100)
            );

        return $this->successPaginated(
            AdminOutletResource::collection($outlets),
            'Daftar outlet berhasil dimuat',
            $outlets
        );
    }

    public function show(int $outletId): JsonResponse
    {
        $outlet = Outlet::find($outletId);

        if (! $outlet) {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan.', 404);
        }

        return $this->successResponse(new AdminOutletResource($outlet), 'Detail outlet berhasil dimuat');
    }

    public function store(OutletRequest $request): JsonResponse
    {
        $validated = $request->validated();

        $outlet = DB::transaction(function () use ($validated, $request) {
            $outlet = Outlet::create($validated);

            // Inisialisasi pivot outlet_menus untuk semua menu yang belum dihapus (BR-08/QA-15)
            foreach (Menu::all() as $menu) {
                OutletMenu::create([
                    'outlet_id' => $outlet->id,
                    'menu_id' => $menu->id,
                    'is_available' => true,
                    'updated_by' => $request->user()->id,
                ]);
            }

            return $outlet;
        });

        return $this->successResponse(
            new AdminOutletResource($outlet),
            'Outlet berhasil ditambahkan',
            201
        );
    }

    public function update(OutletRequest $request, int $outletId): JsonResponse
    {
        $outlet = Outlet::find($outletId);

        if (! $outlet) {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan.', 404);
        }

        $outlet->update($request->validated());

        return $this->successResponse(new AdminOutletResource($outlet), 'Outlet berhasil diperbarui');
    }

    public function destroy(int $outletId): JsonResponse
    {
        $outlet = Outlet::find($outletId);

        if (! $outlet) {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan.', 404);
        }

        // BR-08 / QA-16: tolak hapus bila masih ada pesanan atau staf aktif
        $activeOrders = $outlet->orders()
            ->whereIn('status', [
                Order::STATUS_MENUNGGU,
                Order::STATUS_DIPROSES,
                Order::STATUS_SIAP_DIAMBIL,
            ])
            ->count();

        $activeStaff = User::where('outlet_id', $outlet->id)
            ->where('role', User::ROLE_BARISTA)
            ->where('is_active', true)
            ->count();

        if ($activeOrders > 0 || $activeStaff > 0) {
            return $this->errorResponse(
                'OUTLET_IN_USE',
                'Outlet masih memiliki pesanan aktif atau staf aktif.',
                422,
                [
                    'active_orders' => $activeOrders,
                    'active_staff' => $activeStaff,
                ]
            );
        }

        $outlet->delete();

        return $this->successResponse(null, 'Outlet berhasil dihapus');
    }
}
