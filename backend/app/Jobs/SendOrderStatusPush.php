<?php

namespace App\Jobs;

use App\Models\Order;
use App\Models\UserDeviceToken;
use App\Services\Fcm\FcmClient;
use App\Services\Fcm\FcmTokenUnregisteredException;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;
use Illuminate\Support\Facades\Log;

class SendOrderStatusPush implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    public int $tries = 3;

    /** @var array<int, int> */
    public array $backoff = [30, 120, 300];

    public int $timeout = 30;

    public function __construct(
        public readonly int $orderId,
        public readonly string $targetStatus,
    ) {}

    public function handle(FcmClient $fcm): void
    {
        if (! config('services.fcm.enabled')) {
            return;
        }

        $order = Order::with(['outlet', 'customer', 'items'])->find($this->orderId);

        if ($order === null) {
            return;
        }

        $tokens = UserDeviceToken::where('user_id', $order->customer_id)->get();

        if ($tokens->isEmpty()) {
            Log::info('Push FCM dilewati: pelanggan tanpa device token.', [
                'order_id' => $this->orderId,
                'status' => $this->targetStatus,
            ]);

            return;
        }

        $message = $this->buildMessage($order);

        foreach ($tokens as $token) {
            try {
                $fcm->sendToToken($token->token, $message);
            } catch (FcmTokenUnregisteredException) {
                // Token mati: hapus tanpa retry.
                $token->delete();
            }
        }
    }

    /**
     * Payload FCM dibangun dari snapshot BR-05 / cancel_reason, seluruh data bertipe string.
     *
     * @return array<string, mixed>
     */
    private function buildMessage(Order $order): array
    {
        $outletName = (string) $order->outlet?->name;
        $pickupCode = (string) $order->pickup_code;

        if ($this->targetStatus === Order::STATUS_SIAP_DIAMBIL) {
            $items = $order->items
                ->map(fn ($item) => $item->quantity.'× '.$item->menu_name_snapshot)
                ->implode(', ');

            $body = $outletName.' · '.$items.' · Total Rp '
                .number_format((int) $order->total_amount, 0, ',', '.').' (bayar di kasir)';

            $data = [
                'type' => 'ORDER_READY',
                'order_id' => (string) $order->id,
                'pickup_code' => $pickupCode,
                'status' => Order::STATUS_SIAP_DIAMBIL,
                'outlet_name' => $outletName,
            ];

            $title = "Pesanan {$pickupCode} Siap Diambil!";
        } else {
            $cancelReason = (string) $order->cancel_reason;

            $body = $outletName.': '.$cancelReason;
            $title = "Pesanan {$pickupCode} Dibatalkan";

            $data = [
                'type' => 'ORDER_CANCELLED',
                'order_id' => (string) $order->id,
                'pickup_code' => $pickupCode,
                'status' => Order::STATUS_DIBATALKAN,
                'outlet_name' => $outletName,
                'cancel_reason' => $cancelReason,
            ];
        }

        return [
            'notification' => [
                'title' => $title,
                'body' => $body,
            ],
            'data' => $data,
            'android' => [
                'priority' => 'HIGH',
                'notification' => [
                    'channel_id' => 'kopikita_orders',
                ],
            ],
        ];
    }
}
