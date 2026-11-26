<?php

namespace App\Http\Requests\Api\V1\Admin;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class OutletRequest extends FormRequest
{
    /**
     * Determine if the user is authorized to make this request.
     */
     public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $data = [];
        foreach (['open_time', 'close_time'] as $key) {
            if ($this->exists($key)) {
                $data[$key] = $this->normalizeTime($this->input($key));
            }
        }
        if ($data !== []) {
            $this->merge($data);
        }
    }

    private function normalizeTime(mixed $value): mixed
    {
        if (! is_string($value)) {
            return $value;
        }

        $value = trim($value);

        if (preg_match('/^(\d{1,2}):(\d{2})$/', $value, $m)) {
            return sprintf('%02d:%s:00', (int) $m[1], $m[2]);
        }

        if (preg_match('/^(\d{1,2}):(\d{2}):(\d{2})$/', $value, $m)) {
            return sprintf('%02d:%s:%s', (int) $m[1], $m[2], $m[3]);
        }

        return $value;
    }

    public function rules(): array
    {
        $isCreate = $this->isMethod('POST');
        $requiredRule = $isCreate ? 'required' : 'sometimes';
        $outletId = $this->route('outletId');

        return [
            'code' => [
                $requiredRule,
                'string',
                'max:20',
                Rule::unique('outlets', 'code')->ignore($outletId),
            ],
            'name' => [$requiredRule, 'string', 'max:100'],
            'location_detail' => [$requiredRule, 'string', 'max:255'],
            'open_time' => [$requiredRule, 'string', 'date_format:H:i:s'],
            'close_time' => [$requiredRule, 'string', 'date_format:H:i:s', 'after:open_time'],
            'is_active' => ['sometimes', 'boolean'],
        ];
    }

    public function messages(): array
    {
        return [
            'code.required' => 'Kode outlet wajib diisi.',
            'code.string' => 'Kode outlet harus berupa teks.',
            'code.max' => 'Kode outlet tidak boleh lebih dari 20 karakter.',
            'code.unique' => 'Kode outlet sudah digunakan. Silakan gunakan kode lain.',
            'name.required' => 'Nama outlet wajib diisi.',
            'name.string' => 'Nama outlet harus berupa teks.',
            'name.max' => 'Nama outlet tidak boleh lebih dari 100 karakter.',
            'location_detail.required' => 'Detail lokasi outlet wajib diisi.',
            'location_detail.string' => 'Detail lokasi outlet harus berupa teks.',
            'location_detail.max' => 'Detail lokasi outlet tidak boleh lebih dari 255 karakter.',
            'open_time.required' => 'Waktu buka outlet wajib diisi.',
            'open_time.string' => 'Waktu buka outlet harus berupa teks.',
            'open_time.date_format' => 'Format waktu buka outlet tidak valid. Gunakan format HH:MM:SS (contoh: 08:00:00).',
            'close_time.required' => 'Waktu tutup outlet wajib diisi.',
            'close_time.string' => 'Waktu tutup outlet harus berupa teks.',
            'close_time.date_format' => 'Format waktu tutup outlet tidak valid. Gunakan format HH:MM:SS (contoh: 22:00:00).',
            'close_time.after' => 'Waktu tutup outlet harus setelah waktu buka outlet.',
        ];
    }

}
