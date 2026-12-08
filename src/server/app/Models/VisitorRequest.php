<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class VisitorRequest extends Model
{
    use HasFactory;

    protected $table = 'tbl_visitor_requests';
    protected $primaryKey = 'request_id';

    protected $fillable = [
        'visitor_id',
        'resident_id',
        'guard_id',
        'requested_by',
        'visit_date',
        'visit_end_date',
        'visit_time',
        'purpose',
        'status',
        'notes',
        'guard_remarks',
    ];

    protected $appends = ['guard', 'qr_code_payload'];

    public function visitor()
    {
        return $this->belongsTo(Visitor::class, 'visitor_id', 'visitor_id');
    }

    public function resident()
    {
        return $this->belongsTo(User::class, 'resident_id', 'user_id');
    }

    public function securityGuard()
    {
        return $this->belongsTo(User::class, 'guard_id', 'user_id');
    }

    public function getGuardAttribute()
    {
        return $this->relationLoaded('securityGuard') ? $this->securityGuard : $this->securityGuard()->first();
    }

    public static function signQrPayload(int $requestId, int $visitorId, string $visitDate): string
    {
        $sig = strtoupper(substr(
            hash_hmac('sha256', "{$requestId}|{$visitorId}|{$visitDate}", (string) config('app.key')),
            0,
            10
        ));

        return "OAKWOOD-VP:{$requestId}:{$sig}";
    }

    public function getQrCodePayloadAttribute(): ?string
    {
        $status = strtoupper((string) $this->status);
        if (! in_array($status, ['APPROVED', 'CONFIRMED', 'COMPLETED'], true)) {
            return null;
        }

        if (! $this->request_id || ! $this->visitor_id || ! $this->visit_date) {
            return null;
        }

        $dateStr = \Carbon\Carbon::parse($this->visit_date)->toDateString();

        return self::signQrPayload((int) $this->request_id, (int) $this->visitor_id, $dateStr);
    }

    public function notifications()
    {
        return $this->hasMany(Notification::class, 'request_id', 'request_id');
    }
}
