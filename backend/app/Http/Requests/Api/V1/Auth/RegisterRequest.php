<?php

namespace App\Http\Requests\Api\V1\Auth;

use Illuminate\Foundation\Http\FormRequest;

class RegisterRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'name' => ['required', 'string', 'max:100'],
            'email' => ['required', 'email', 'max:150', 'unique:users,email'],
            'phone_number' => ['required', 'string', 'regex:/^(\+62|62|0)8[1-9][0-9]{6,11}$/'],
            'password' => ['required', 'string', 'min:8'],
        ];
    }

    public function messages(): array
    {
        return [
            'phone_number.required' => 'Nomor HP wajib diisi untuk akun pelanggan.',
            'phone_number.regex' => 'Format nomor HP Indonesia tidak valid (contoh: 081234567890).',
            'password.required' => 'Kata sandi wajib diisi untuk akun pelanggan.',
            'password.min' => 'Kata sandi harus memiliki minimal 8 karakter.',
            'email.unique' => 'Email sudah digunakan. Silakan gunakan email lain.',
            'email.email' => 'Format email tidak valid.',
        ];
    }
}