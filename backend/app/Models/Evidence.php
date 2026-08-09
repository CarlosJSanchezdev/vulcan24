<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class Evidence extends Model
{
    use HasFactory;

    protected $table = 'evidences';

    const TYPE_BEFORE = 'before';
    const TYPE_AFTER = 'after';

    protected $fillable = [
        'service_request_id',
        'type',
        'file_path',
        'notes',
    ];

    public function serviceRequest()
    {
        return $this->belongsTo(ServiceRequest::class);
    }
}
