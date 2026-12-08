<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Notification extends Model
{
    protected $table = 'tbl_notifications';

    protected $primaryKey = 'notification_id';

    protected $fillable = [
        'request_id',
        'user_id',
        'title',
        'message',
        'type',
        'is_read',
    ];

    protected function casts(): array
    {
        return [
            'is_read' => 'boolean',
        ];
    }

    protected static function booted(): void
    {
        static::created(function (Notification $notification): void {
            if (! $notification->user_id || $notification->is_read) {
                return;
            }

            try {
                // Keep push body clean if internal JSON metadata was appended
                $rawMessage = (string) ($notification->message ?? '');
                $cleanBody = preg_replace('/\s*\|\s*\{.*$/s', '', $rawMessage);
                $cleanBody = trim($cleanBody ?: $rawMessage);
                if (mb_strlen($cleanBody) > 220) {
                    $cleanBody = mb_substr($cleanBody, 0, 217) . '...';
                }

                \App\Services\FcmService::sendToUser(
                    (int) $notification->user_id,
                    (string) ($notification->title ?: 'Oakwood Subdivision'),
                    $cleanBody,
                    [
                        'notification_id' => $notification->notification_id,
                        'type' => $notification->type ?? 'general',
                        'request_id' => $notification->request_id,
                    ]
                );
            } catch (\Throwable $e) {
                // Never break main request flow if push delivery fails
            }
        });
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id', 'user_id');
    }

    public function visitorRequest(): BelongsTo
    {
        return $this->belongsTo(VisitorRequest::class, 'request_id', 'request_id');
    }
}
