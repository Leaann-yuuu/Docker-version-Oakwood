<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Announcement;
use App\Models\Notification;
use App\Models\User;
use App\Services\ActivityLogService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AnnouncementController extends Controller
{
    public function index(): JsonResponse
    {
        $announcements = Announcement::with('author:user_id,first_name,last_name,username')
            ->where('is_active', true)
            ->where(function ($q) {
                $q->whereNull('expires_at')->orWhere('expires_at', '>=', now());
            })
            ->orderByDesc('created_at')
            ->limit(20)
            ->get();

        return response()->json([
            'announcements' => $announcements,
        ], 200);
    }

    public function store(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'title' => ['required', 'string', 'max:150'],
            'message' => ['required', 'string', 'max:2000'],
            'priority' => ['nullable', 'in:info,warning,urgent'],
            'expires_at' => ['nullable', 'date'],
        ]);

        $admin = $request->user();
        $priority = $validated['priority'] ?? 'info';

        $announcement = Announcement::create([
            'user_id' => $admin->user_id,
            'title' => trim($validated['title']),
            'message' => trim($validated['message']),
            'priority' => $priority,
            'is_active' => true,
            'expires_at' => $validated['expires_at'] ?? null,
        ]);

        // Broadcast to all active approved residents (also triggers FCM push via Notification::booted)
        $residents = User::where('role', 'resident')
            ->where('is_deleted', false)
            ->where('is_approved', true)
            ->get();

        foreach ($residents as $resident) {
            Notification::create([
                'user_id' => $resident->user_id,
                'title' => "HOA Notice: {$announcement->title}",
                'message' => $announcement->message,
                'type' => 'hoa_announcement',
                'is_read' => false,
            ]);
        }

        ActivityLogService::record('hoa_announcement_broadcast', $admin->username, $admin->user_id, $request, [
            'announcement_id' => $announcement->announcement_id,
            'priority' => $priority,
            'notified_count' => $residents->count(),
        ]);

        return response()->json([
            'message' => "Announcement broadcast to {$residents->count()} active resident(s).",
            'announcement' => $announcement->load('author:user_id,first_name,last_name,username'),
            'notified_count' => $residents->count(),
        ], 201);
    }

    public function destroy(Announcement $announcement): JsonResponse
    {
        $announcement->update(['is_active' => false]);

        return response()->json([
            'message' => 'Announcement removed.',
        ], 200);
    }
}
