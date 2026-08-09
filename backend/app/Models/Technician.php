<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class Technician extends Model
{
    use HasFactory;

    protected $fillable = [
        'user_id',
        'specialty',
        'availability',
        'latitude',
        'longitude',
        'rating',
        'service_center_id',
    ];

    protected function casts(): array
    {
        return [
            'availability' => 'boolean',
            'latitude' => 'decimal:8',
            'longitude' => 'decimal:8',
            'rating' => 'decimal:2',
        ];
    }

    public function user()
    {
        return $this->belongsTo(User::class);
    }

    public function serviceCenter()
    {
        return $this->belongsTo(User::class, 'service_center_id');
    }

    public function serviceRequests()
    {
        return $this->hasMany(ServiceRequest::class);
    }
}
