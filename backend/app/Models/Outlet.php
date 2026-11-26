<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;

class Outlet extends Model
{
use HasFactory,SoftDeletes;

    protected $table = 'outlets';

    protected $fillable = [
        'code',
        'name',
        'location_detail',
        'open_time',
        'close_time',
        'is_active',
    ];

    protected function casts(): array
    {
        return [
            'is_active' => 'boolean',
        ];
    }

    public function baristas(): HasMany
    {
        return $this->hasMany(User::class)->where('role', User::ROLE_BARISTA);
    }

    public function outletMenus(): HasMany
    {
        return $this->hasMany(OutletMenu::class);
    }

    public function menus(): BelongsToMany
    {
        return $this->belongsToMany(Menu::class, 'outlet_menus')
            ->withPivot('is_available')
            ->withTimestamps();
    }

    public function orders(): HasMany
    {
        return $this->hasMany(Order::class);
    }

    public function scopeActive(Builder $query): Builder
    {
        return $query->where('is_active', true);
    }

    public function isOpenAt(?\DateTimeInterface $time = null): bool
    {
        if (! $this->is_active) {
            return false;
        }

        $current = ($time ?? now())->format('H:i:s');

        return $current >= $this->open_time && $current <= $this->close_time;
    }
}