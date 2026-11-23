<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Order extends Model
{
    use HasFactory;

    public const STATUS_MENUNGGU     = 'MENUNGGU';
    public const STATUS_DIPROSES     = 'DIPROSES';
    public const STATUS_SIAP_DIAMBIL = 'SIAP_DIAMBIL';
    public const STATUS_SELESAI      = 'SELESAI';
    public const STATUS_DIBATALKAN   = 'DIBATALKAN';

    protected $table = 'orders';

    protected $fillable = [
        'outlet_id',
        'customer_id',
        'pickup_code',
        'pickup_date',
        'status',
        'total_amount',
        'customer_note',
        'cancel_reason',
        'cancelled_at',
    ];

    protected function casts(): array
    {
        return [
            'pickup_date'  => 'date',
            'total_amount' => 'integer',
            'cancelled_at' => 'datetime',
        ];
    }

    public function outlet(): BelongsTo
    {
        return $this->belongsTo(Outlet::class);
    }

    public function customer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'customer_id');
    }

    public function items(): HasMany
    {
        return $this->hasMany(OrderItem::class);
    }

    public function statusLogs(): HasMany
    {
        return $this->hasMany(OrderStatusLog::class)->orderBy('changed_at');
    }

    public function scopeQueueForOutlet(Builder $query, int $outletId, array $statuses = [self::STATUS_MENUNGGU, self::STATUS_DIPROSES]): Builder
    {
        return $query->where('outlet_id', $outletId)
            ->whereIn('status', $statuses)
            ->orderBy('created_at');
    }
}