<?php
namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Admin\CategoryRequest;
use App\Http\Resources\Api\V1\CategoryResource;
use App\Models\Category;
use App\Models\Menu;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;

class CategoryController extends Controller
{
    use ApiResponse;

    public function store(CategoryRequest $request): JsonResponse
    {
        $validated = $request->validated();

        if (! isset($validated['sort_order'])) {
            $validated['sort_order'] = (int) Category::max('sort_order') + 1;
        }

        $category = Category::create($validated);

        return $this->successResponse(
            new CategoryResource($category),
            'Kategori berhasil ditambahkan',
            201
        );
    }

    public function update(CategoryRequest $request, int $categoryId): JsonResponse
    {
        $category = Category::find($categoryId);

        if (! $category) {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'Kategori tidak ditemukan.', 404);
        }

        $category->update($request->validated());

        return $this->successResponse(new CategoryResource($category), 'Kategori berhasil diperbarui');
    }

    public function destroy(int $categoryId): JsonResponse
    {
        $category = Category::find($categoryId);

        if (! $category) {
            return $this->errorResponse('RESOURCE_NOT_FOUND', 'Kategori tidak ditemukan.', 404);
        }

        // BR-08 / QA-20: tolak hapus bila masih ada menu aktif (belum soft-deleted)
        $menuCount = Menu::where('category_id', $category->id)->count();

        if ($menuCount > 0) {
            return $this->errorResponse(
                'CATEGORY_IN_USE',
                'Kategori masih dipakai menu aktif.',
                422,
                ['menu_count' => $menuCount]
            );
        }

        $category->delete();

        return $this->successResponse(null, 'Kategori berhasil dihapus');
    }
}