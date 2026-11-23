<?php

namespace App\Http\Requests\Api\V1\Admin;

use App\Models\Order;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateOrderStatusRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'status' => [
                'required',
                'string',
                Rule::in([
                    Order::STATUS_DIPROSES,
                    Order::STATUS_SIAP_DIAMBIL,
                    Order::STATUS_SELESAI,
                    Order::STATUS_DIBATALKAN,
                ]),
            ],
            'cancel_reason' => [
                Rule::requiredIf(fn () => $this->input('status') === Order::STATUS_DIBATALKAN),
                'nullable',
                'string',
                'min:5',
                'max:255',
            ],
        ];
    }

    public function messages(): array
    {
        return [
            'status.in' => 'Status tujuan harus salah satu dari: DIPROSES, SIAP_DIAMBIL, SELESAI, atau DIBATALKAN.',
            'cancel_reason.required' => 'Alasan pembatalan wajib diisi jika status diubah menjadi DIBATALKAN.',
        ];
    }
}