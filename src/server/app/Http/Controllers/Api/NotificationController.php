<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Notification;
use Illuminate\Http\Request;

class NotificationController extends Controller
{
    private function sanitizeNotificationForResponse(Notification $notification): Notification
    {
        if ($notification->type === 'registration_approval') {
            $data = json_decode((string) $notification->message, true);
            if (is_array($data)) {
                if (! empty($data['target_user_id'])) {
                    $targetUser = \App\Models\User::with('vehicles')->find($data['target_user_id']);
                    if ($targetUser) {
                        $primaryVehicle = $targetUser->vehicles->first();
                        $fullName = trim(($targetUser->first_name ?? '') . ' ' . ($targetUser->last_name ?? ''));
                        $data['full_name'] = $data['full_name'] ?? ($data['name'] ?? ($fullName !== '' ? $fullName : $targetUser->username));
                        $data['email'] = $data['email'] ?? $targetUser->email;
                        $data['role'] = $data['role'] ?? $targetUser->role;
                        $data['contact_number'] = $data['contact_number'] ?? $targetUser->contact_number;
                        $data['birth_date'] = $data['birth_date'] ?? $targetUser->birth_date;
                        $data['vehicle_type'] = $data['vehicle_type'] ?? ($primaryVehicle?->car_model ?: $targetUser->car_model);
                        $data['plate_number'] = $data['plate_number'] ?? ($primaryVehicle?->plate_number ?: $targetUser->plate_number);

                        if (empty($data['or_cr_image']) && ! empty($primaryVehicle?->or_cr_image)) {
                            $data['or_cr_image'] = '/api/resident-documents/or_cr/' . basename($primaryVehicle->or_cr_image);
                        }
                        if (empty($data['valid_id_image']) && ! empty($primaryVehicle?->license_image)) {
                            $data['valid_id_image'] = '/api/resident-documents/license/' . basename($primaryVehicle->license_image);
                        }
                    }
                }

                // Never expose plaintext passwords or internal credentials in API responses
                unset($data['plain_password'], $data['password']);

                $notification->message = json_encode($data);
            }
        }

        return $notification;
    }

    public function index(Request $request)
    {
        $notifications = Notification::where('user_id', $request->user()->user_id)
            ->with(['visitorRequest.visitor', 'visitorRequest.securityGuard'])
            ->orderByDesc('created_at')
            ->paginate(20);

        $notifications->getCollection()->transform(
            fn (Notification $notification) => $this->sanitizeNotificationForResponse($notification)
        );

        return response()->json(['notifications' => $notifications], 200);
    }

    public function show(Request $request, Notification $notification)
    {
        if ((int) $notification->user_id !== (int) $request->user()->user_id) {
            return response()->json(['message' => 'Not found.'], 404);
        }

        $notification->load(['visitorRequest.visitor', 'visitorRequest.securityGuard']);
        $this->sanitizeNotificationForResponse($notification);

        return response()->json(['notification' => $notification], 200);
    }

    public function destroyAll(Request $request)
    {
        Notification::where('user_id', $request->user()->user_id)->delete();

        return response()->json(['message' => 'All notifications deleted.'], 200);
    }

    public function markRead(Request $request, Notification $notification)
    {
        if ((int) $notification->user_id !== (int) $request->user()->user_id) {
            return response()->json(['message' => 'Not found.'], 404);
        }

        $notification->update(['is_read' => true]);

        return response()->json(['message' => 'Notification marked as read.'], 200);
    }

    public function markAllRead(Request $request)
    {
        Notification::where('user_id', $request->user()->user_id)
            ->where('is_read', false)
            ->update(['is_read' => true]);

        return response()->json(['message' => 'All notifications marked as read.'], 200);
    }

    public function destroy(Request $request, Notification $notification)
    {
        if ((int) $notification->user_id !== (int) $request->user()->user_id) {
            return response()->json(['message' => 'Not found.'], 404);
        }

        $notification->delete();

        return response()->json(['message' => 'Notification deleted.'], 200);
    }

    public function approve(Request $request, Notification $notification)
    {
        if ((int) $notification->user_id !== (int) $request->user()->user_id) {
            return response()->json(['message' => 'Not found.'], 404);
        }

        if ($notification->type !== 'registration_approval') {
            return response()->json(['message' => 'Invalid notification type.'], 400);
        }

        $data = json_decode($notification->message, true);
        if (!$data || !isset($data['target_user_id'])) {
            return response()->json(['message' => 'Invalid notification payload.'], 400);
        }

        $user = \App\Models\User::find($data['target_user_id']);
        if (!$user) {
            return response()->json(['message' => 'User not found.'], 404);
        }

        $user->update(['is_approved' => true]);
        $user->vehicles()->update(['status' => 'approved']);

        $plainPassword = $data['plain_password'];
        $email = trim((string) $user->email);
        
        $mailError = null;
        try {
            \Illuminate\Support\Facades\Mail::to($email)->send(
                new \App\Mail\ResidentGateAccessWelcomeMail(
                    $user,
                    $plainPassword,
                    config('gate.portal_url')
                )
            );
        } catch (\Throwable $e) {
            report($e);
            $mailError = $e->getMessage();
        }

        $notification->delete();

        Notification::where('type', 'registration_approval')
            ->where('message', 'like', '%"target_user_id":' . $user->user_id . '%')
            ->delete();

        return response()->json([
            'message' => $mailError 
                ? 'Account approved, but credentials email failed: ' . $mailError
                : 'Account approved. Login credentials have been sent to the registered email address.',
            'mail_sent' => $mailError === null,
        ], 200);
    }

    public function reject(Request $request, Notification $notification)
    {
        if ((int) $notification->user_id !== (int) $request->user()->user_id) {
            return response()->json(['message' => 'Not found.'], 404);
        }

        if ($notification->type !== 'registration_approval') {
            return response()->json(['message' => 'Invalid notification type.'], 400);
        }

        $data = json_decode($notification->message, true);
        if (!$data || !isset($data['target_user_id'])) {
            return response()->json(['message' => 'Invalid notification payload.'], 400);
        }

        $user = \App\Models\User::find($data['target_user_id']);
        if ($user) {
            $user->delete();
        }

        $notification->delete();

        Notification::where('type', 'registration_approval')
            ->where('message', 'like', '%"target_user_id":' . $data['target_user_id'] . '%')
            ->delete();

        return response()->json([
            'message' => 'Registration request rejected and account removed.',
        ], 200);
    }
}
