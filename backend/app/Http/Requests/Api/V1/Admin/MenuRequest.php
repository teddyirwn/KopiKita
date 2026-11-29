<?php

namespace App\Http\Requests\Api\V1\Admin;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class MenuRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        $isCreate = $this->isMethod('POST');
        $requiredRule = $isCreate ? 'required' : 'sometimes';
        $menuId = $this->route('menuId');

        // FormData multipart: string kosong berarti "kosongkan deskripsi".
        if ($this->exists('description') && $this->input('description') === '') {
            $this->merge(['description' => null]);
        }

        return [
            'category_id' => [$requiredRule, 'integer', 'exists:categories,id'],
            'code' => [
                $requiredRule,
                'string',
                'max:30',
                Rule::unique('menus', 'code')->ignore($menuId),
            ],
            'name' => [$requiredRule, 'string', 'max:120'],
            'description' => ['nullable', 'string'],
            // Gambar menu hanya via upload file (multipart).
            'image_url' => [
                'nullable',
                'image',
                'mimes:jpg,jpeg,png,webp',
                'max:2048',
            ],
            'base_price' => [$requiredRule, 'integer', 'min:1000'],
            'is_active' => ['sometimes', 'boolean'],
        ];
    }

    public function messages(): array
    {
        return [
            'image_url.image' => 'File harus berupa gambar.',
            'image_url.mimes' => 'Format gambar harus jpg, jpeg, png, atau webp.',
            'image_url.max' => 'Ukuran gambar maksimal 2 MB.',
            'base_price.min' => 'Harga dasar menu minimal Rp 1.000.',
            'code.unique' => 'Kode menu sudah digunakan. Silakan gunakan kode lain.',
            'category_id.exists' => 'Kategori menu tidak ditemukan.',
            'code.max' => 'Kode menu maksimal 30 karakter.',
            'name.max' => 'Nama menu maksimal 120 karakter.',
            'name.required' => 'Nama menu wajib diisi.',
            'code.required' => 'Kode menu wajib diisi.',
            'category_id.required' => 'Kategori menu wajib diisi.',
            'base_price.required' => 'Harga dasar menu wajib diisi.',
        ];
    }
}
