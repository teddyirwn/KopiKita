<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Admin\MenuRequest;
use App\Http\Requests\Api\V1\Admin\UpdateMenuAvailabilityRequest;
use App\Http\Resources\Api\V1\MenuResource;
use App\Models\Menu;
use App\Models\Outlet;
use App\Models\OutletMenu;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

class MenuController extends Controller
{
    use ApiResponse;

    public function updateAvailability(UpdateMenuAvailabilityRequest $request, int $outletId, int $menuId): JsonResponse
    {
        $outlet = Outlet::find($outletId);
        $menu = Menu::find($menuId);

        if (! $outlet || ! $menu) {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'Outlet atau menu tidak ditemukan.', 404);
        }

        $outletMenu = OutletMenu::where('outlet_id', $outlet->id)
            ->where('menu_id', $menu->id)
            ->first();

        if (! $outletMenu) {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'Menu tidak terdaftar di outlet ini.', 404);
        }

        $outletMenu->update([
            'is_available' => $request->boolean('is_available'),
            'updated_by' => $request->user()->id,
        ]);

        return $this->successResponse([
            'outlet_id' => $outlet->id,
            'menu_id' => $menu->id,
            'is_available' => (bool) $outletMenu->is_available,
        ], 'Status ketersediaan menu berhasil diperbarui');
    }

    public function store(MenuRequest $request): JsonResponse
    {
        $validated = $request->validated();
        unset($validated['image']); // file ditangani terpisah di bawah

        $menu = DB::transaction(function () use ($validated, $request) {
            $menu = Menu::create([
                'category_id' => $validated['category_id'],
                'code' => $validated['code'],
                'name' => $validated['name'],
                'description' => $validated['description'] ?? null,
                'image_url' => $request->hasFile('image') ? $this->storeImage($request) : null,
                'base_price' => $validated['base_price'],
                'is_active' => $validated['is_active'] ?? true,
            ]);

            foreach (Outlet::all() as $outlet) {
                OutletMenu::create([
                    'outlet_id' => $outlet->id,
                    'menu_id' => $menu->id,
                    'is_available' => true,
                    'updated_by' => $request->user()->id,
                ]);
            }

            return $menu->load('category');
        });

        return $this->successResponse(
            new MenuResource($menu),
            'Menu baru berhasil ditambahkan',
            201
        );
    }

    public function update(MenuRequest $request, int $menuId): JsonResponse
    {
        $menu = Menu::find($menuId);

        if (! $menu) {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'Menu tidak ditemukan.', 404);
        }

        $validated = $request->validated();

        $oldImageUrl = $menu->image_url;
        $fileUploaded = $request->hasFile('image');

        unset($validated['image']);

        // Upload file baru menimpa image_url; tanpa file, image_url lama dipertahankan.
        if ($fileUploaded) {
            $validated['image_url'] = $this->storeImage($request);
        }

        $menu->update($validated);
        $menu->load('category');

        // Hapus file lama hanya bila file baru diunggah dan file lama lokal (storage/menus).
        if ($fileUploaded && $this->isLocalImage($oldImageUrl)) {
            Storage::disk('public')->delete('menus/'.basename((string) $oldImageUrl));
        }

        return $this->successResponse(
            new MenuResource($menu),
            'Data menu berhasil diperbarui'
        );
    }

    /**
     * Simpan file gambar menu ke disk public dan kembalikan URL absolutnya.
     */
    private function storeImage(MenuRequest $request): string
    {
        $path = $request->file('image')->store('menus', 'public');

        return url('storage/'.$path);
    }

    private function isLocalImage(?string $imageUrl): bool
    {
        return $imageUrl !== null && str_contains($imageUrl, '/storage/menus/');
    }

    public function destroy(int $menuId): JsonResponse
    {
        $menu = Menu::find($menuId);

        if (! $menu) {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'Menu tidak ditemukan.', 404);
        }

        $menu->delete();

        return $this->successResponse(null, 'Menu berhasil dihapus');
    }
}
