<?php
namespace App\Http\Requests\Api\V1\Profile;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateProfileRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        $userId = $this->user()->id;

        $rules = [
            'name' => ['required', 'string', 'max:100'],
            'email' => [
                'required',
                'email',
                'max:150',
                Rule::unique('users', 'email')->ignore($userId),
            ],
            'phone_number' => ['sometimes', 'nullable', 'string', 'regex:/^(\+62|62|0)8[1-9][0-9]{6,11}$/'],
        ];

        if ($this->user()->role === 'customer') {
            $rules['phone_number'] = ['required', 'string', 'regex:/^(\+62|62|0)8[1-9][0-9]{6,11}$/'];
        }

        return $rules;
    }

    protected function prepareForValidation(): void
    {
        if ($this->filled('email')) {
            $this->merge(['email' => strtolower(trim((string) $this->input('email')))]);
        }
        if ($this->filled('phone_number')) {
            $this->merge(['phone_number' => trim((string) $this->input('phone_number'))]);
        }
    }

    public function messages(): array
    {
        return [
            'phone_number.required' => 'Nomor HP wajib diisi untuk pelanggan.',
            'phone_number.regex' => 'Format nomor HP Indonesia tidak valid (contoh: 081234567890).',
            'email.unique' => 'Email sudah dipakai akun lain.',
        ];
    }
}