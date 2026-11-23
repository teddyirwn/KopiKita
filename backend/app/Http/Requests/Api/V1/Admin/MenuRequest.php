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
            'image_url' => ['nullable', 'url', 'max:255'],
            'base_price' => [$requiredRule, 'integer', 'min:1000'],
            'is_active' => ['sometimes', 'boolean'],
        ];
    }
}