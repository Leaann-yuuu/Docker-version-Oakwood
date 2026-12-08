<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\GateLog;
use App\Models\SystemStatus;
use App\Services\ActivityLogService;
use App\Services\GateService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Laravel\Sanctum\PersonalAccessToken;

class GateController extends Controller
{
    public function status()
    {
        $system = SystemStatus::current();
        $system->checkHealth();

        $entranceUrl = $system->entrance_camera_stream_url ?: $system->camera_stream_url ?: env('ESP32_CAM_ENTRANCE_STREAM_URL', env('ESP32_CAM_STREAM_URL', 'http://192.168.2.100:81/stream'));
        $exitUrl = $system->exit_camera_stream_url ?: env('ESP32_CAM_EXIT_STREAM_URL', env('ESP32_CAM_STREAM_URL', 'http://192.168.2.105:81/stream'));

        return response()->json([
            'gate_status' => $system->gate_status,
            'camera_status' => $system->entrance_camera_status,
            'entrance_camera_status' => $system->entrance_camera_status,
            'exit_camera_status' => $system->exit_camera_status,
            'sensor_status' => $system->sensor_status,
            'camera_stream_url' => $entranceUrl,
            'entrance_camera_stream_url' => $entranceUrl,
            'exit_camera_stream_url' => $exitUrl,
            'entrance_active_plate' => SystemStatus::getActivePlateInfo('IN'),
            'exit_active_plate' => SystemStatus::getActivePlateInfo('OUT'),
        ]);
    }

    public function verify(Request $request)
    {
        $validated = $request->validate([
            'plate_number' => ['required', 'string', 'max:20'],
            'direction' => ['nullable', 'in:IN,OUT,in,out'],
            'capture_image' => ['nullable', 'image', 'mimes:png,jpg,jpeg'],
        ]);

        $result = GateService::verifyAccess(
            $validated['plate_number'],
            $validated['direction'] ?? null,
            $request->file('capture_image')
        );

        return response()->json($result, 200);
    }

    public function toggleGate(Request $request)
    {
        $validated = $request->validate([
            'gate_status' => ['required', 'in:open,closed'],
        ]);

        $system = SystemStatus::current();
        $system->update(['gate_status' => $validated['gate_status']]);

        return response()->json([
            'message' => 'Gate status updated.',
            'gate_status' => $system->gate_status,
        ]);
    }

    /**
     * Guard-only mobile gate remote (digital RFID substitute).
     * Dispatches directly to local Python/Arduino bridge (<150ms) and logs full audit trail.
     */
    public function guardRemoteControl(Request $request)
    {
        $validated = $request->validate([
            'gate' => ['required', 'in:entrance,exit,both'],
            'action' => ['required', 'in:open_cycle,hold_open,close'],
            'reason' => ['nullable', 'string', 'max:120'],
            'plate_number' => ['nullable', 'string', 'max:20'],
        ]);

        $user = $request->user();
        $gate = $validated['gate'];
        $action = $validated['action'];
        $reason = trim((string) ($validated['reason'] ?? ''));

        if (! app()->runningUnitTests()) {
            $cooldownKey = "guard_remote_cooldown_{$user->user_id}_{$gate}_{$action}";
            if (! Cache::add($cooldownKey, true, 2)) {
                return response()->json([
                    'message' => 'Please wait 2 seconds before sending the same gate command again.',
                ], 429);
            }
        }

        $targetStatus = $action === 'close' ? 'closed' : 'open';
        $system = SystemStatus::current();
        $system->update(['gate_status' => $targetStatus]);

        $bridgeDispatched = false;
        $arduinoConnected = false;

        if (! app()->runningUnitTests()) {
            $bridgeBase = rtrim((string) env('GATE_BRIDGE_URL', 'http://host.docker.internal:5000'), '/');
            $internalKey = (string) env('GATE_INTERNAL_KEY', 'oakwood-guard-bridge-2026');

            try {
                $resp = Http::timeout(2)
                    ->withHeaders(['X-Gate-Internal-Key' => $internalKey])
                    ->post("{$bridgeBase}/gate/command", [
                        'gate' => $gate,
                        'action' => $action,
                        'guard' => $user->username ?? $user->owner_name,
                        'reason' => $reason !== '' ? $reason : null,
                    ]);

                if ($resp->successful()) {
                    $bridgeDispatched = true;
                    $arduinoConnected = (bool) $resp->json('arduino_connected', false);
                }
            } catch (\Throwable $e) {
                // Keep SystemStatus synced so polling fallback picks it up if bridge was unreachable
            }
        }

        $guardDisplayName = $user->owner_name ?: $user->username ?: 'Security Guard';
        $plateDisplay = strtoupper(trim((string) ($validated['plate_number'] ?? ''))) ?: 'GUARD-RFID';
        $ownerLabel = "Guard: {$guardDisplayName}" . ($reason !== '' ? " ({$reason})" : '');

        $gateLog = null;
        if ($action !== 'close') {
            $gateLog = GateLog::create([
                'user_id' => $user->user_id,
                'plate_number' => $plateDisplay,
                'owner_name' => $ownerLabel,
                'car_model' => 'Guard Mobile Remote',
                'car_color' => strtoupper($gate),
                'direction' => $gate === 'exit' ? 'OUT' : 'IN',
                'status' => 'authorized',
                'logged_at' => now(),
            ]);
        }

        ActivityLogService::record('guard_mobile_gate_remote', $user->username, $user->user_id, $request, [
            'gate' => $gate,
            'action' => $action,
            'reason' => $reason !== '' ? $reason : null,
            'plate_number' => $plateDisplay,
            'bridge_dispatched' => $bridgeDispatched,
        ]);

        $actionLabel = match ($action) {
            'open_cycle' => 'opened (IR auto-close active)',
            'hold_open' => 'held open',
            'close' => 'closed',
        };

        return response()->json([
            'message' => ucfirst($gate) . " gate {$actionLabel}.",
            'gate' => $gate,
            'action' => $action,
            'gate_status' => $system->fresh()->gate_status,
            'bridge_dispatched' => $bridgeDispatched,
            'arduino_connected' => $arduinoConnected,
            'log' => $gateLog,
        ], 200);
    }

    /**
     * Recent mobile remote actuations triggered by guards.
     */
    public function guardRemoteHistory()
    {
        $history = GateLog::where('car_model', 'Guard Mobile Remote')
            ->orWhere('plate_number', 'GUARD-RFID')
            ->orderByDesc('logged_at')
            ->limit(15)
            ->get();

        return response()->json([
            'history' => $history,
        ], 200);
    }

    public function updateSystemHealth(Request $request)
    {
        $validated = $request->validate([
            'camera_status' => ['nullable', 'in:online,offline'],
            'entrance_camera_status' => ['nullable', 'in:online,offline'],
            'exit_camera_status' => ['nullable', 'in:online,offline'],
            'sensor_status' => ['nullable', 'in:online,offline'],
            'camera_stream_url' => ['nullable', 'string', 'max:500'],
            'entrance_camera_stream_url' => ['nullable', 'string', 'max:500'],
            'exit_camera_stream_url' => ['nullable', 'string', 'max:500'],
        ]);

        $system = SystemStatus::current();

        if (isset($validated['entrance_camera_stream_url'])) {
            $validated['camera_stream_url'] = $validated['entrance_camera_stream_url'];
        }
        if (isset($validated['entrance_camera_status'])) {
            $validated['camera_status'] = $validated['entrance_camera_status'];
        }
        if (isset($validated['camera_stream_url']) && ! isset($validated['entrance_camera_stream_url'])) {
            $validated['entrance_camera_stream_url'] = $validated['camera_stream_url'];
        }
        if (isset($validated['camera_status']) && ! isset($validated['entrance_camera_status'])) {
            $validated['entrance_camera_status'] = $validated['camera_status'];
        }

        $system->update(array_filter($validated));

        return response()->json(['system' => $system], 200);
    }

    public function checkPlate(Request $request)
    {
        $validated = $request->validate([
            'plate_number' => ['required', 'string', 'max:20'],
        ]);

        return response()->json(
            GateService::checkPlateRegistration($validated['plate_number']),
            200
        );
    }

    public function authorizedPlates()
    {
        return response()->json(
            GateService::getAuthorizedPlates(),
            200
        );
    }

    public function cameraSnapshot(Request $request)
    {
        $validated = $request->validate([
            'location' => ['required', 'in:entrance,exit'],
        ]);

        $filename = $validated['location'] === 'exit' ? 'camera_exit.jpg' : 'camera_entrance.jpg';
        $localPath = public_path($filename);

        if (file_exists($localPath)) {
            clearstatcache(true, $localPath);
            if (time() - filemtime($localPath) < 10) {
                return response()->file($localPath, [
                    'Content-Type' => 'image/jpeg',
                    'Cache-Control' => 'no-store, no-cache, must-revalidate',
                    'Pragma' => 'no-cache',
                ]);
            }
        }

        $system = SystemStatus::current();
        $streamUrl = $validated['location'] === 'exit'
            ? ($system->exit_camera_stream_url ?: env('ESP32_CAM_EXIT_STREAM_URL', 'http://192.168.2.105:81/stream'))
            : ($system->entrance_camera_stream_url ?: $system->camera_stream_url ?: env('ESP32_CAM_ENTRANCE_STREAM_URL', env('ESP32_CAM_STREAM_URL', 'http://192.168.2.100:81/stream')));

        if (! $streamUrl) {
            return response()->json(['message' => 'No camera configured for this location.'], 404);
        }

        if (str_starts_with(strtolower($streamUrl), 'rtsp://')) {
            $host = request()->getHost() ?: '127.0.0.1';
            $targetUrl = $validated['location'] === 'exit'
                ? "http://{$host}:5000/snapshot/exit"
                : "http://{$host}:5000/snapshot";
            return redirect($targetUrl);
        }

        $parts = parse_url($streamUrl);
        $host = $parts['host'] ?? null;
        $port = $parts['port'] ?? 80;
        $online = false;

        if ($host) {
            $connection = @fsockopen($host, $port, $errno, $errstr, 1.0);
            if (is_resource($connection)) {
                fclose($connection);
                $online = true;
            }
        }

        if (!$online) {
            return response()->json(['message' => 'Camera is offline or unreachable.'], 503);
        }

        $baseUrl = rtrim($streamUrl, '/');
        $candidates = array_values(array_unique(array_filter([
            $baseUrl . (str_contains($baseUrl, '?') ? '&' : '?') . 't=' . time(),
            GateService::resolveCaptureUrl($streamUrl),
            preg_replace('/\/stream\/?$/i', '/jpg', $baseUrl),
        ])));

        foreach ($candidates as $url) {
            try {
                $response = Http::timeout(6)
                    ->withHeaders(['Accept' => 'image/*'])
                    ->get($url . (str_contains($url, '?') ? '&' : '?') . 't=' . time());

                if (! $response->successful()) {
                    continue;
                }

                $contentType = $response->header('Content-Type') ?? 'image/jpeg';
                if (! str_starts_with($contentType, 'image/')) {
                    continue;
                }

                return response($response->body(), 200, [
                    'Content-Type' => $contentType,
                    'Cache-Control' => 'no-store, no-cache, must-revalidate',
                ]);
            } catch (\Throwable) {
                continue;
            }
        }

        return response()->json(['message' => 'Unable to capture frame from camera.'], 502);
    }

    /**
     * Stream proxy: Relay the ESP32-CAM MJPEG stream through the Laravel backend.
     * This avoids the browser's mixed-content restriction (HTTPS page → HTTP camera)
     * and the ESP32-CAM's single-client stream limitation.
     */
    public function cameraStreamProxy(Request $request)
    {
        // 1. Manually authenticate the request using either the Bearer token or query parameter token.
        // This is necessary because HTML <img> tags cannot send custom headers (like Authorization: Bearer ...).
        $tokenString = $request->query('token') ?? $request->bearerToken();
        $authenticated = false;

        if ($tokenString) {
            if (str_starts_with($tokenString, 'Bearer ')) {
                $tokenString = substr($tokenString, 7);
            }
            if (strpos($tokenString, '|') !== false) {
                [$id, $tokenString] = explode('|', $tokenString, 2);
            }
            
            $tokenModel = PersonalAccessToken::findToken($tokenString);
            if ($tokenModel && $tokenModel->tokenable) {
                $authenticated = true;
            }
        } else {
            // Fall back to Sanctum auth guard if a token was set in session/cookie or normal auth context
            if (auth('sanctum')->check()) {
                $authenticated = true;
            }
        }

        if (!$authenticated) {
            return response()->json(['message' => 'Unauthorized stream access.'], 401);
        }

        $validated = $request->validate([
            'location' => ['required', 'in:entrance,exit'],
        ]);

        $filename = $validated['location'] === 'exit' ? 'camera_exit.jpg' : 'camera_entrance.jpg';
        $localPath = public_path($filename);
        $useLocalFile = false;

        if (file_exists($localPath)) {
            clearstatcache(true, $localPath);
            if (time() - filemtime($localPath) < 10) { // If updated in the last 10 seconds
                $useLocalFile = true;
            }
        }

        if ($useLocalFile) {
            return response()->file($localPath, [
                'Cache-Control' => 'no-cache, no-store, must-revalidate',
                'Pragma' => 'no-cache',
                'Expires' => '0',
            ]);
        }

        $system = SystemStatus::current();
        $streamUrl = $validated['location'] === 'exit'
            ? ($system->exit_camera_stream_url ?: env('ESP32_CAM_EXIT_STREAM_URL', 'http://192.168.2.105:81/stream'))
            : ($system->entrance_camera_stream_url ?: $system->camera_stream_url ?: env('ESP32_CAM_ENTRANCE_STREAM_URL', env('ESP32_CAM_STREAM_URL', 'http://192.168.2.100:81/stream')));

        if (! $streamUrl) {
            return response()->json(['message' => 'No camera stream URL configured for this location.'], 404);
        }

        if (str_starts_with(strtolower($streamUrl), 'rtsp://')) {
            $host = request()->getHost() ?: '127.0.0.1';
            $targetUrl = $validated['location'] === 'exit'
                ? "http://{$host}:5000/stream/exit"
                : "http://{$host}:5000/stream";
            return redirect($targetUrl);
        }

        $parts = parse_url($streamUrl);
        $host = $parts['host'] ?? null;
        $port = $parts['port'] ?? 80;
        $online = false;

        if ($host) {
            $connection = @fsockopen($host, $port, $errno, $errstr, 1.0);
            if (is_resource($connection)) {
                fclose($connection);
                $online = true;
            }
        }

        if (!$online) {
            return response()->json(['message' => 'Camera is offline or unreachable.'], 503);
        }

        // Open a raw cURL connection to the ESP32-CAM MJPEG stream (Direct streaming fallback)
        return response()->stream(function () use ($streamUrl) {
            $ch = curl_init();
            curl_setopt_array($ch, [
                CURLOPT_URL => $streamUrl,
                CURLOPT_RETURNTRANSFER => false,
                CURLOPT_FOLLOWLOCATION => true,
                CURLOPT_CONNECTTIMEOUT => 5,
                CURLOPT_TIMEOUT => 0, // no timeout — stream indefinitely
                CURLOPT_WRITEFUNCTION => function ($ch, $data) {
                    echo $data;
                    if (ob_get_level()) {
                        ob_flush();
                    }
                    flush();

                    // Stop if the client disconnected
                    if (connection_aborted()) {
                        return 0; // returning 0 tells cURL to abort
                    }

                    return strlen($data);
                },
            ]);

            curl_exec($ch);
            curl_close($ch);
        }, 200, [
            'Content-Type' => 'multipart/x-mixed-replace; boundary=123456789000000000000987654321',
            'Cache-Control' => 'no-store, no-cache, must-revalidate',
            'Pragma' => 'no-cache',
            'Connection' => 'close',
            'X-Accel-Buffering' => 'no',
        ]);
    }

    public function testConnection(Request $request)
    {
        $validated = $request->validate([
            'url' => ['required', 'string', 'max:500'],
        ]);

        $url = $validated['url'];
        $parts = parse_url($url);
        $host = $parts['host'] ?? null;
        $port = $parts['port'] ?? 80;

        if (! $host) {
            return response()->json(['online' => false, 'message' => 'Invalid URL format.'], 200);
        }

        $connection = @fsockopen($host, $port, $errno, $errstr, 1.0);

        if (is_resource($connection)) {
            fclose($connection);
            return response()->json(['online' => true], 200);
        }

        return response()->json(['online' => false, 'message' => 'Connection timed out or refused.'], 200);
    }

    public function getCaptureImage(string $filename)
    {
        $safeName = basename($filename);
        if (empty($safeName)) {
            abort(404, 'Capture not found.');
        }

        $candidates = [
            storage_path('app/private/public/img/gate/captures/' . $safeName),
            storage_path('app/public/img/gate/captures/' . $safeName),
            storage_path('app/public/captured_images/' . $safeName),
            storage_path('app/private/' . $safeName),
            public_path('captured_images/' . $safeName),
            public_path('captured_images/Exit Capture/' . $safeName),
            base_path('../captured_images/' . $safeName),
            base_path('../captured_images/Exit Capture/' . $safeName),
        ];

        foreach ($candidates as $candidate) {
            if (file_exists($candidate) && is_file($candidate)) {
                $mime = mime_content_type($candidate) ?: 'image/jpeg';
                return response()->file($candidate, [
                    'Content-Type' => $mime,
                    'Cache-Control' => 'public, max-age=86400',
                    'Access-Control-Allow-Origin' => '*',
                ]);
            }
        }

        abort(404, 'Capture not found.');
    }
}

