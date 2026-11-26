<?php

namespace App\Http\Requests\Api\V1\Admin;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class AdminUserRequest extends FormRequest
{
     public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        $isCreate = $this->isMethod('POST');
        $userId = $this->route('userId');

        return [
            'role' => ['sometimes', Rule::in(['barista'])],
            'name' => [$isCreate ? 'required' : 'sometimes', 'string', 'max:100'],
            'email' => [
                $isCreate ? 'required' : 'sometimes',
                'email',
                'max:150',
                Rule::unique('users', 'email')->ignore($userId),
            ],
            'phone_number' => ['sometimes', 'nullable', 'string', 'max:20', 'regex:/^(\+62|62|0)8[1-9][0-9]{6,11}$/'],
            'password' => [$isCreate ? 'required' : 'sometimes', 'string', 'min:8'],
            'outlet_id' => [
                $isCreate ? 'required' : 'sometimes',
                'integer',
                Rule::exists('outlets', 'id')->where('is_active', true)->whereNull('deleted_at'),
            ],
            'is_active' => ['sometimes', 'boolean'],
        ];
    }

    public function messages(): array
    {
        return [
            'role.in' => 'Role akun yang dibuat harus barista.',
            'outlet_id.exists' => 'outlet_id harus merujuk outlet aktif yang belum dihapus.',
        ];
    }
}
