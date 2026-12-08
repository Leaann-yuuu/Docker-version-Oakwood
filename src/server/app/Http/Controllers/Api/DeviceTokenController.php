<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\DeviceToken;
use App\Services\FcmService;
use Illuminate\Http\Request;

class DeviceTokenController extends Controller
{
    public function register(Request $request)
    {
        $validated = $request->validate([
            'fcm_token' => ['required', 'string', 'max:512'],
            'platform' => ['nullable', 'string', 'max:30'],
            'device_name' => ['nullable', 'string', 'max:120'],
        ]);

        $user = $request->user();

        DeviceToken::updateOrCreate(
            ['fcm_token' => $validated['fcm_token']],
            [
                'user_id' => $user->user_id,
                'platform' => $validated['platform'] ?? 'android',
                'device_name' => $validated['device_name'] ?? null,
                'last_used_at' => now(),
            ]
        );

        return response()->json([
            'message' => 'Device registered for push notifications.',
            'fcm_configured' => FcmService::isConfigured(),
        ], 200);
    }

    public function unregister(Request $request)
    {
        $validated = $request->validate([
            'fcm_token' => ['required', 'string', 'max:512'],
        ]);

        DeviceToken::where('user_id', $request->user()->user_id)
            ->where('fcm_token', $validated['fcm_token'])
            ->delete();

        return response()->json([
            'message' => 'Device unregistered from push notifications.',
        ], 200);
    }

    public function testPush(Request $request)
    {
        if (! FcmService::isConfigured()) {
            return response()->json([
                'message' => 'Firebase service-account.json is not configured on the server yet.',
                'expected_path' => FcmService::credentialsPath(),
            ], 503);
        }

        $sent = FcmService::sendToUser(
            $request->user()->user_id,
            'Oakwood Push Notifications Active',
            'Instant gate & visitor alerts are working on your phone!',
            ['type' => 'test_push']
        );

        return response()->json([
            'message' => $sent > 0
                ? "Test push sent to {$sent} device(s)."
                : 'No registered Android devices found for your account yet. Log in on the mobile app first.',
            'sent_count' => $sent,
        ], 200);
    }
}
