<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\GateLog;
use App\Models\Notification;
use App\Models\SystemStatus;
use App\Models\User;
use Illuminate\Http\Request;
use Laravel\Sanctum\PersonalAccessToken;

class RealtimeEventController extends Controller
{
    /**
     * Server-Sent Events (SSE) endpoint pushing unread notification counts
     * and gate status updates in real time without repeated polling requests.
     *
     * Supports both `Authorization: Bearer <token>` and `?token=<token>`
     * because native browser EventSource cannot attach custom headers.
     */
    public function stream(Request $request)
    {
        $user = $this->resolveUser($request);

        if (! $user) {
            return response()->json(['message' => 'Unauthenticated.'], 401);
        }

        $once = $request->boolean('once', false);

        if (session_status() === PHP_SESSION_ACTIVE) {
            session_write_close();
        }

        return response()->stream(function () use ($user, $once) {
            echo "retry: 3000\n\n";

            $lastHash = null;
            $deadline = microtime(true) + 25.0;

            do {
                if (connection_aborted()) {
                    break;
                }

                $payload = $this->buildSnapshot($user);
                $encoded = json_encode($payload);
                $hash = md5((string) $encoded);

                if ($hash !== $lastHash) {
                    echo "event: update\n";
                    echo "data: {$encoded}\n\n";
                    $lastHash = $hash;
                } else {
                    echo ": ping\n\n";
                }

                if (ob_get_level() > 0) {
                    @ob_flush();
                }
                flush();

                if ($once) {
                    break;
                }

                sleep(2);
            } while (microtime(true) < $deadline);
        }, 200, [
            'Content-Type' => 'text/event-stream',
            'Cache-Control' => 'no-cache, no-store, must-revalidate',
            'Connection' => 'keep-alive',
            'X-Accel-Buffering' => 'no',
        ]);
    }

    private function resolveUser(Request $request): ?User
    {
        if (auth('sanctum')->check()) {
            $user = auth('sanctum')->user();

            return $user instanceof User ? $user : null;
        }

        $tokenString = $request->query('token') ?? $request->bearerToken();
        if (! is_string($tokenString) || trim($tokenString) === '') {
            return null;
        }

        $tokenString = trim($tokenString);
        if (str_starts_with($tokenString, 'Bearer ')) {
            $tokenString = substr($tokenString, 7);
        }

        $tokenModel = PersonalAccessToken::findToken($tokenString);
        if (! $tokenModel || ! ($tokenModel->tokenable instanceof User)) {
            return null;
        }

        return $tokenModel->tokenable;
    }

    private function buildSnapshot(User $user): array
    {
        $unreadCount = Notification::where('user_id', $user->user_id)
            ->where('is_read', false)
            ->count();

        $latestNotificationId = Notification::where('user_id', $user->user_id)
            ->max('notification_id');

        $gateStatus = SystemStatus::query()->value('gate_status') ?? 'closed';
        $latestGateLogId = GateLog::query()->max('gate_log_id');

        return [
            'unread_notifications' => $unreadCount,
            'latest_notification_id' => $latestNotificationId ? (int) $latestNotificationId : null,
            'gate_status' => $gateStatus,
            'latest_gate_log_id' => $latestGateLogId ? (int) $latestGateLogId : null,
            'timestamp' => now()->toIso8601String(),
        ];
    }
}
