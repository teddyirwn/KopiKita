<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\CategoryResource;
use App\Http\Resources\Api\V1\MenuResource;
use App\Http\Resources\Api\V1\OutletResource;
use App\Models\Category;
use App\Models\Menu;
use App\Models\Outlet;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class CatalogController extends Controller
{
    use ApiResponse;

    public function outlets(): JsonResponse
    {
        $outlets = Outlet::active()->orderBy('id')->get();

        return $this->successResponse(
            OutletResource::collection($outlets),
            'Daftar outlet berhasil dimuat'
        );
    }

    public function categories(): JsonResponse
    {
        $categories = Category::orderBy('sort_order')->orderBy('id')->get();

        return $this->successResponse(
            CategoryResource::collection($categories),
            'Daftar kategori berhasil dimuat'
        );
    }

    public function outletMenus(Request $request, int $outletId): JsonResponse
    {
        $outlet = Outlet::active()->find($outletId);

        if (!$outlet) {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'Outlet tidak ditemukan.', 404);
        }

        $query = Menu::active()
            ->whereHas(
                'outletMenus',
                fn ($q) => $q->where('outlet_id', $outlet->id)
            )
            ->with([
                'category',
                'outletMenus' => fn ($q) => $q->where('outlet_id', $outlet->id),
            ]);

        if ($request->filled('category_id')) {
            $query->where('category_id', (int) $request->query('category_id'));
        }

        if ($request->filled('search')) {
            $search = trim((string) $request->query('search'));
            $query->where('name', 'like', "%{$search}%");
        }

        $menus = $query->orderBy('category_id')->orderBy('id')->get();

        return $this->successResponse([
            'outlet' => new OutletResource($outlet),
            'menus' => MenuResource::collection($menus),
        ], 'Katalog menu outlet berhasil dimuat');
    }
}