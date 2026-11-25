<?php

namespace App\Http\Requests\Api\V1\Order;

use Illuminate\Foundation\Http\FormRequest;

class StoreOrderRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'outlet_id' => ['required', 'integer', 'exists:outlets,id'],
            'pickup_date' => ['nullable', 'date'],
            'customer_note' => ['nullable', 'string', 'max:500'],
            'items' => ['required', 'array', 'min:1'],
            'items.*.menu_id' => ['required', 'integer'],
            // Batas 1-5 porsi per menu (BR-03) ditegakkan di OrderService setelah
            // agregasi duplikat, mengembalikan kode error MAX_QUANTITY_EXCEEDED sesuai kontrak.
            'items.*.quantity' => ['required', 'integer', 'min:1', 'max:50'],
        ];
    }

    public function messages(): array
    {
        return [
            'items.required' => 'Keranjang pesanan tidak boleh kosong.',
            'items.min' => 'Minimal harus memesan 1 item menu.',
        ];
    }
}
