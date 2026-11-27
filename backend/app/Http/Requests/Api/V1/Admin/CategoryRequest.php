<?php

namespace App\Http\Requests\Api\V1\Admin;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;
use Illuminate\Support\Str;


class CategoryRequest extends FormRequest
{
     public function authorize(): bool
    {
        return true;
    }

   protected function prepareForValidation(): void
    {
        if ($this->filled('name') && (! $this->filled('slug') || $this->input('slug') === '')) {
            $this->merge([
                'slug' => Str::slug((string) $this->input('name')),
            ]);
        }
    }

    public function rules(): array
    {
        $isCreate = $this->isMethod('POST');
        $requiredRule = $isCreate ? 'required' : 'sometimes';
        $categoryId = $this->route('categoryId');

        return [
            'name' => [
                $requiredRule,
                'string',
                'max:100',
                Rule::unique('categories', 'name')->ignore($categoryId),
            ],
            'slug' => [
                'sometimes',
                'string',
                'max:100',
                'regex:/^[a-z0-9]+(?:-[a-z0-9]+)*$/',
                Rule::unique('categories', 'slug')->ignore($categoryId),
            ],
            'icon' => ['sometimes', 'nullable', 'string', 'max:100'],
            'sort_order' => ['sometimes', 'integer', 'min:0'],
        ];
    }

    public function messages(): array
    {
        return [
            'name.required' => 'Nama kategori wajib diisi.',
            'name.unique' => 'Nama kategori sudah digunakan. Silakan gunakan nama lain.',
            'slug.regex' => 'Format slug tidak valid. Hanya huruf kecil, angka, dan tanda hubung (-) yang diperbolehkan.',
            'sort_order.integer' => 'Urutan harus berupa angka.',
            'sort_order.min' => 'Urutan harus bernilai 0 atau lebih.',
        ];
    }
}
