<?php

namespace App\Services;

use App\Models\DeviceToken;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * Pure-PHP Firebase Cloud Messaging (FCM) HTTP v1 sender.
 *
 * Uses a Firebase Service Account JSON file placed at:
 *   storage/app/firebase/service-account.json
 * (or custom path via FIREBASE_CREDENTIALS env variable).
 */
class FcmService
{
    private const OAUTH_TOKEN_URL = 'https://oauth2.googleapis.com/token';
    private const FCM_SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';
    private const ANDROID_CHANNEL_ID = 'oakwood_gate_alerts';

    public static function credentialsPath(): string
    {
        $configured = env('FIREBASE_CREDENTIALS');
        if ($configured) {
            if (str_starts_with($configured, '/') || preg_match('/^[A-Za-z]:[\\\\\\/]/', $configured)) {
                return $configured;
            }
            return base_path($configured);
        }

        return storage_path('app/firebase/service-account.json');
    }

    public static function isConfigured(): bool
    {
        if (app()->runningUnitTests()) {
            return false;
        }

        $path = self::credentialsPath();
        return is_file($path) && is_readable($path);
    }

    /**
     * Send a push notification to all registered devices of a given user.
     */
    public static function sendToUser(int $userId, string $title, string $body, array $data = []): int
    {
        if (! self::isConfigured()) {
            return 0;
        }

        $tokens = DeviceToken::where('user_id', $userId)->pluck('fcm_token')->all();
        if (empty($tokens)) {
            return 0;
        }

        return self::sendToTokens($tokens, $title, $body, $data);
    }

    /**
     * Send a push notification to a list of FCM registration tokens.
     */
    public static function sendToTokens(array $tokens, string $title, string $body, array $data = []): int
    {
        if (! self::isConfigured() || empty($tokens)) {
            return 0;
        }

        $creds = self::loadCredentials();
        if (! $creds) {
            return 0;
        }

        $accessToken = self::getAccessToken($creds);
        if (! $accessToken) {
            return 0;
        }

        $projectId = $creds['project_id'];
        $endpoint = "https://fcm.googleapis.com/v1/projects/{$projectId}/messages:send";

        // FCM HTTP v1 requires all data map values to be strings
        $stringData = [];
        foreach ($data as $k => $v) {
            if ($v !== null) {
                $stringData[(string) $k] = is_scalar($v) ? (string) $v : json_encode($v);
            }
        }

        $sentCount = 0;
        foreach ($tokens as $token) {
            try {
                $payload = [
                    'message' => [
                        'token' => $token,
                        'notification' => [
                            'title' => $title,
                            'body' => $body,
                        ],
                        'android' => [
                            'priority' => 'HIGH',
                            'notification' => [
                                'channel_id' => self::ANDROID_CHANNEL_ID,
                                'sound' => 'default',
                                'default_vibrate_timings' => true,
                                'notification_priority' => 'PRIORITY_MAX',
                            ],
                        ],
                        'apns' => [
                            'headers' => [
                                'apns-priority' => '10',
                            ],
                            'payload' => [
                                'aps' => [
                                    'sound' => 'default',
                                    'content-available' => 1,
                                ],
                            ],
                        ],
                    ],
                ];

                if (! empty($stringData)) {
                    $payload['message']['data'] = $stringData;
                }

                $response = Http::timeout(8)
                    ->withToken($accessToken)
                    ->post($endpoint, $payload);

                if ($response->successful()) {
                    $sentCount++;
                    continue;
                }

                $errorCode = data_get($response->json(), 'error.details.0.errorCode')
                    ?? data_get($response->json(), 'error.status');

                // Remove dead / uninstalled device tokens automatically
                if (in_array($errorCode, ['UNREGISTERED', 'INVALID_ARGUMENT', 'NOT_FOUND'], true)) {
                    DeviceToken::where('fcm_token', $token)->delete();
                } else {
                    Log::warning('FCM send failed', [
                        'status' => $response->status(),
                        'error' => $response->body(),
                    ]);
                }
            } catch (\Throwable $e) {
                Log::warning('FCM send exception: ' . $e->getMessage());
            }
        }

        return $sentCount;
    }

    private static function loadCredentials(): ?array
    {
        $path = self::credentialsPath();
        if (! is_file($path)) {
            return null;
        }

        $decoded = json_decode((string) file_get_contents($path), true);
        if (! is_array($decoded) || empty($decoded['client_email']) || empty($decoded['private_key']) || empty($decoded['project_id'])) {
            Log::error('Invalid Firebase service-account.json file at ' . $path);
            return null;
        }

        return $decoded;
    }

    private static function getAccessToken(array $creds): ?string
    {
        $cacheKey = 'fcm_oauth_token_' . md5($creds['client_email'] . '|' . $creds['project_id']);

        return Cache::remember($cacheKey, now()->addMinutes(50), function () use ($creds) {
            $now = time();
            $header = self::base64UrlEncode(json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
            $claims = self::base64UrlEncode(json_encode([
                'iss' => $creds['client_email'],
                'scope' => self::FCM_SCOPE,
                'aud' => self::OAUTH_TOKEN_URL,
                'iat' => $now,
                'exp' => $now + 3600,
            ]));

            $signingInput = "{$header}.{$claims}";
            $signature = '';
            $signed = openssl_sign($signingInput, $signature, $creds['private_key'], OPENSSL_ALGO_SHA256);

            if (! $signed) {
                Log::error('Failed to sign Firebase JWT with OpenSSL.');
                return null;
            }

            $jwt = $signingInput . '.' . self::base64UrlEncode($signature);

            $response = Http::asForm()->timeout(8)->post(self::OAUTH_TOKEN_URL, [
                'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                'assertion' => $jwt,
            ]);

            if (! $response->successful()) {
                Log::error('Failed to fetch Firebase OAuth2 token', [
                    'status' => $response->status(),
                    'body' => $response->body(),
                ]);
                return null;
            }

            return $response->json('access_token');
        });
    }

    private static function base64UrlEncode(string $data): string
    {
        return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
    }
}
