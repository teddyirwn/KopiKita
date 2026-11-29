<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;

class DeviceTokenRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'token' => ['required', 'string', 'min:10', 'max:255'],
            'platform' => ['required', 'string', 'in:android,ios'],
        ];
    }

    protected function prepareForValidation(): void
    {
        if ($this->filled('token')) {
            $this->merge(['token' => trim((string) $this->input('token'))]);
        }

        if ($this->filled('platform')) {
            $this->merge(['platform' => strtolower(trim((string) $this->input('platform')))]);
        }
    }

    public function messages(): array
    {
        return [
            'token.required' => 'Token perangkat wajib diisi.',
            'token.min' => 'Token perangkat minimal 10 karakter.',
            'token.max' => 'Token perangkat maksimal 255 karakter.',
            'platform.required' => 'Platform wajib dipilih.',
            'platform.in' => 'Platform harus android atau ios.',
        ];
    }
}
