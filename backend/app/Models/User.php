<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Tymon\JWTAuth\Contracts\JWTSubject;

class User extends Authenticatable implements JWTSubject
{
    use HasFactory, Notifiable;

    protected $fillable = [
        'name',
        'email',
        'password',
        'phone',
        'role',
        'photo',
        'address',
        'document',
    ];

    protected $hidden = [
        'password',
        'remember_token',
    ];

    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
        ];
    }

    public function getJWTIdentifier(): mixed
    {
        return $this->getKey();
    }

    public function getJWTCustomClaims(): array
    {
        return ['role' => $this->role];
    }

    public function vehicles()
    {
        return $this->hasMany(Vehicle::class);
    }

    public function technician()
    {
        return $this->hasOne(Technician::class);
    }

    public function serviceRequests()
    {
        return $this->hasMany(ServiceRequest::class, 'user_id');
    }

    public function isClient(): bool
    {
        return $this->role === 'client';
    }

    public function isTechnician(): bool
    {
        return $this->role === 'technician';
    }

    public function isServiceCenter(): bool
    {
        return $this->role === 'service_center';
    }

    public function isAdmin(): bool
    {
        return $this->role === 'admin';
    }
}
