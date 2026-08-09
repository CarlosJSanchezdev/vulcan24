<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class Payment extends Model
{
    use HasFactory;

    const METHOD_PSE = 'pse';
    const METHOD_DEBIT_CARD = 'debit_card';
    const METHOD_CREDIT_CARD = 'credit_card';
    const METHOD_NEQUI = 'nequi';
    const METHOD_DAVIPLATA = 'daviplata';
    const METHOD_CASH = 'cash';

    const STATUS_PENDING = 'pending';
    const STATUS_COMPLETED = 'completed';
    const STATUS_FAILED = 'failed';
    const STATUS_REFUNDED = 'refunded';

    protected $fillable = [
        'service_request_id',
        'method',
        'amount',
        'status',
        'transaction_id',
        'payment_gateway',
        'payment_link',
    ];

    protected function casts(): array
    {
        return [
            'amount' => 'decimal:2',
        ];
    }

    public function serviceRequest()
    {
        return $this->belongsTo(ServiceRequest::class);
    }
}
