<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Mail\ResidentGateAccessWelcomeMail;
use App\Models\Notification;
use App\Models\User;
use App\Models\Vehicle;
use App\Services\ActivityLogService;
use App\Services\GateService;
use App\Services\UsernameService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Mail;

class ResidentController extends Controller
{
    public function __construct(
        private readonly UsernameService $usernameService,
    ) {}
    public function loadResidents(Request $request)
    {
        $search = $request->input('search');

        $residents = User::with(['gender', 'vehicles'])
            ->where('role', 'resident')
            ->where('is_deleted', false)
            ->orderBy('last_name')
            ->orderBy('first_name');

        if ($search) {
            $residents->where(function ($q) use ($search) {
                $q->where('first_name', 'like', "%{$search}%")
                    ->orWhere('middle_name', 'like', "%{$search}%")
                    ->orWhere('last_name', 'like', "%{$search}%")
                    ->orWhere('plate_number', 'like', "%{$search}%")
                    ->orWhere('contact_number', 'like', "%{$search}%")
                    ->orWhere('username', 'like', "%{$search}%")
                    ->orWhere('email', 'like', "%{$search}%")
                    ->orWhereHas('vehicles', function ($vq) use ($search) {
                        $vq->where('plate_number', 'like', "%{$search}%")
                            ->orWhere('car_model', 'like', "%{$search}%")
                            ->orWhere('car_color', 'like', "%{$search}%");
                    });
            });
        }

        $paginated = $residents->paginate(15);

        return response()->json(['residents' => $paginated], 200);
    }

    public function storeResident(Request $request)
    {
        $validated = $this->validateResident($request);
        $plainPassword = $validated['password'];

        $age = date_diff(date_create($validated['birth_date']), date_create('now'))->y;

        $primaryPlate = !empty($validated['plate_number']) ? strtoupper($validated['plate_number']) : '';
        $primaryModel = $validated['car_model'] ?? '';
        $primaryColor = $validated['car_color'] ?? '';

        if (!empty($validated['vehicles']) && is_array($validated['vehicles'])) {
            $first = $validated['vehicles'][0];
            $primary = collect($validated['vehicles'])->firstWhere('is_primary', true) ?? $first;
            $primaryPlate = strtoupper(trim($primary['plate_number']));
            $primaryModel = trim($primary['car_model']);
            $primaryColor = trim($primary['car_color']);
        }

        $username = $validated['username'] ?? $this->usernameService->generate(
            $validated['first_name'],
            $validated['last_name'],
            $validated['middle_name'] ?? null,
        );

        $user = User::create([
            'role' => 'resident',
            'first_name' => $validated['first_name'],
            'middle_name' => $validated['middle_name'] ?? null,
            'last_name' => $validated['last_name'],
            'gender_id' => $validated['gender'],
            'birth_date' => $validated['birth_date'],
            'age' => $age,
            'email' => $validated['email'],
            'username' => $username,
            'password' => $plainPassword,
            'contact_number' => $validated['contact_number'],
            'address' => $validated['address'],
            'plate_number' => $primaryPlate,
            'car_model' => $primaryModel,
            'car_color' => $primaryColor,
        ]);

        if (!empty($validated['vehicles']) && is_array($validated['vehicles'])) {
            $vehicles = array_slice($validated['vehicles'], 0, 10);
            foreach ($vehicles as $idx => $v) {
                $isPrimary = !empty($v['is_primary']) || ($idx === 0 && !collect($vehicles)->contains('is_primary', true));
                $user->vehicles()->create([
                    'plate_number' => strtoupper(trim($v['plate_number'])),
                    'car_model' => trim($v['car_model']),
                    'car_color' => trim($v['car_color']),
                    'is_primary' => $isPrimary,
                ]);
            }
        } elseif ($primaryPlate) {
            $user->vehicles()->create([
                'plate_number' => $primaryPlate,
                'car_model' => $primaryModel,
                'car_color' => $primaryColor,
                'is_primary' => true,
            ]);
        }

        $user->load(['gender', 'vehicles']);

        $mailError = null;

        $credentialsMailbox = trim((string) $user->email);

        if (! filter_var($credentialsMailbox, FILTER_VALIDATE_EMAIL)) {
            $mailError = 'The registered resident does not have a valid email address.';
        } else {
            try {
                \Illuminate\Support\Facades\Log::info("Sending credentials email to: " . $credentialsMailbox);
                Mail::to($credentialsMailbox)->send(new ResidentGateAccessWelcomeMail(
                    $user,
                    $plainPassword,
                    config('gate.portal_url'),
                ));
            } catch (\Throwable $e) {
                report($e);
                $mailError = $e->getMessage();
            }
        }

        return response()->json([
            'message' => $mailError
                ? 'Resident saved, but credentials email failed. Check mail_error.'
                : 'Resident successfully saved. Credentials email sent to the resident email address.',
            'mail_sent' => $mailError === null,
            'mail_error' => $mailError,
            'mail_recipient' => $credentialsMailbox,
            'resident' => $user,
        ], 200);
    }

    public function updateResident(Request $request, User $resident)
    {
        if ($resident->role !== 'resident' || $resident->is_deleted) {
            return response()->json(['message' => 'Resident not found.'], 404);
        }

        $validated = $this->validateResident($request, $resident->user_id);
        $age = date_diff(date_create($validated['birth_date']), date_create('now'))->y;

        $update = [
            'first_name' => $validated['first_name'],
            'middle_name' => $validated['middle_name'] ?? null,
            'last_name' => $validated['last_name'],
            'gender_id' => $validated['gender'],
            'birth_date' => $validated['birth_date'],
            'age' => $age,
            'email' => $validated['email'],
            'username' => $validated['username'],
            'contact_number' => $validated['contact_number'],
            'address' => $validated['address'],
        ];

        if ($request->has('vehicles') && is_array($request->input('vehicles'))) {
            $vehicles = array_slice($validated['vehicles'] ?? [], 0, 10);
            $existingVehicles = $resident->vehicles()->get();
            $defaultOrCr = $existingVehicles->firstWhere('or_cr_image', '!=', null)?->or_cr_image;
            $defaultLicense = $existingVehicles->firstWhere('license_image', '!=', null)?->license_image;

            $resident->vehicles()->delete();
            $primaryVehicle = null;

            foreach ($vehicles as $idx => $v) {
                $isPrimary = !empty($v['is_primary']) || ($idx === 0 && !collect($vehicles)->contains('is_primary', true));
                $normalizedPlate = strtoupper(trim($v['plate_number']));
                $matchedExisting = $existingVehicles->firstWhere('plate_number', $normalizedPlate)
                    ?? ($idx === 0 ? $existingVehicles->first() : null);

                $created = $resident->vehicles()->create([
                    'plate_number' => $normalizedPlate,
                    'car_model' => trim($v['car_model']),
                    'car_color' => trim($v['car_color']),
                    'is_primary' => $isPrimary,
                    'or_cr_image' => $v['or_cr_image'] ?? $matchedExisting?->or_cr_image ?? ($isPrimary ? $defaultOrCr : null),
                    'license_image' => $v['license_image'] ?? $matchedExisting?->license_image ?? ($isPrimary ? $defaultLicense : null),
                    'status' => $v['status'] ?? $matchedExisting?->status ?? 'approved',
                ]);

                if ($isPrimary && !$primaryVehicle) {
                    $primaryVehicle = $created;
                }
            }

            if ($primaryVehicle) {
                $update['plate_number'] = $primaryVehicle->plate_number;
                $update['car_model'] = $primaryVehicle->car_model;
                $update['car_color'] = $primaryVehicle->car_color;
            } elseif (!empty($vehicles[0])) {
                $update['plate_number'] = strtoupper(trim($vehicles[0]['plate_number']));
                $update['car_model'] = trim($vehicles[0]['car_model']);
                $update['car_color'] = trim($vehicles[0]['car_color']);
            } else {
                $update['plate_number'] = '';
                $update['car_model'] = '';
                $update['car_color'] = '';
            }
        } elseif (!empty($validated['plate_number'])) {
            $update['plate_number'] = strtoupper($validated['plate_number']);
            $update['car_model'] = $validated['car_model'];
            $update['car_color'] = $validated['car_color'];

            $resident->vehicles()->updateOrCreate(
                ['plate_number' => $update['plate_number']],
                [
                    'car_model' => $update['car_model'],
                    'car_color' => $update['car_color'],
                    'is_primary' => true,
                ]
            );
        }

        if ($request->filled('password')) {
            $update['password'] = $validated['password'];
        }

        $resident->update($update);

        return response()->json([
            'message' => 'Resident successfully updated.',
            'resident' => $resident->load(['gender', 'vehicles']),
        ], 200);
    }

    public function destroyResident(User $resident)
    {
        if ($resident->role !== 'resident') {
            return response()->json(['message' => 'Resident not found.'], 404);
        }

        $resident->update(['is_deleted' => true]);

        return response()->json(['message' => 'Resident successfully deleted.'], 200);
    }

    public function toggleStatus(Request $request, User $resident)
    {
        if ($resident->role !== 'resident' || $resident->is_deleted) {
            return response()->json(['message' => 'Resident not found.'], 404);
        }

        $nextApproved = $request->has('is_approved')
            ? $request->boolean('is_approved')
            : ! (bool) $resident->is_approved;

        $resident->update(['is_approved' => $nextApproved]);

        $admin = $request->user();
        if (! $nextApproved) {
            // Revoke all active mobile/web tokens immediately when suspended
            $resident->tokens()->delete();

            ActivityLogService::record('resident_account_suspended', $admin?->username ?? 'admin', $admin?->user_id, $request, [
                'target_user_id' => $resident->user_id,
                'resident' => $resident->owner_name,
            ]);

            return response()->json([
                'message' => "Account for {$resident->owner_name} suspended. App login and automated gate access paused.",
                'resident' => $resident->fresh()->load(['gender', 'vehicles']),
            ], 200);
        }

        ActivityLogService::record('resident_account_reactivated', $admin?->username ?? 'admin', $admin?->user_id, $request, [
            'target_user_id' => $resident->user_id,
            'resident' => $resident->owner_name,
        ]);

        try {
            Notification::create([
                'user_id' => $resident->user_id,
                'title' => 'Account Reactivated',
                'message' => 'Your Oakwood Subdivision resident account and gate access have been reactivated by the administrator.',
                'type' => 'account_status',
                'is_read' => false,
            ]);
        } catch (\Throwable $e) {}

        return response()->json([
            'message' => "Account for {$resident->owner_name} reactivated.",
            'resident' => $resident->fresh()->load(['gender', 'vehicles']),
        ], 200);
    }

    private function validateResident(Request $request, ?int $ignoreUserId = null): array
    {
        if ($request->has('username')) {
            $request->merge([
                'username' => $this->usernameService->normalize($request->input('username')),
            ]);
        }

        $hasVehiclesArray = $request->has('vehicles') && is_array($request->input('vehicles'));

        $rules = [
            'first_name' => ['required', 'max:55'],
            'middle_name' => ['nullable', 'max:55'],
            'last_name' => ['required', 'max:55'],
            'gender' => ['required', 'exists:tbl_genders,gender_id'],
            'birth_date' => ['required', 'date'],
            'email' => ['required', 'email', 'max:255'],
            'username' => $this->usernameService->validationRules($ignoreUserId, required: $ignoreUserId !== null),
            'password' => $ignoreUserId === null
                ? ['required', 'string', 'min:6', 'max:50', 'confirmed']
                : ['sometimes', 'nullable', 'string', 'min:6', 'max:50', 'confirmed'],
            'contact_number' => ['required', 'string', 'regex:/^[0-9]{11}$/'],
            'address' => ['required', 'max:255'],
        ];

        if ($hasVehiclesArray) {
            $rules['vehicles'] = ['nullable', 'array', 'max:10'];
            $rules['vehicles.*.plate_number'] = ['required', 'string', 'max:20'];
            $rules['vehicles.*.car_model'] = ['required', 'string', 'max:55'];
            $rules['vehicles.*.car_color'] = ['required', 'string', 'max:55'];
            $rules['vehicles.*.is_primary'] = ['nullable', 'boolean'];
            $rules['vehicles.*.status'] = ['nullable', 'in:approved,pending,rejected,suspended'];
            $rules['plate_number'] = ['nullable', 'max:20'];
            $rules['car_model'] = ['nullable', 'max:55'];
            $rules['car_color'] = ['nullable', 'max:55'];
        } else {
            $rules['plate_number'] = ['nullable', 'max:20'];
            $rules['car_model'] = ['nullable', 'max:55'];
            $rules['car_color'] = ['nullable', 'max:55'];
        }

        return $request->validate($rules, $this->usernameService->validationMessages());
    }

    public function myVehicles(Request $request)
    {
        $vehicles = Vehicle::where('user_id', $request->user()->user_id)
            ->orderByDesc('is_primary')
            ->orderBy('vehicle_id')
            ->get();

        return response()->json(['vehicles' => $vehicles], 200);
    }

    public function addVehicle(Request $request)
    {
        if (!$request->filled('car_model') && $request->filled('vehicle_type')) {
            $request->merge(['car_model' => $request->input('vehicle_type')]);
        }

        $validated = $request->validate([
            'plate_number' => ['required', 'string', 'max:20'],
            'car_model' => ['required', 'string', 'max:55'],
            'car_color' => ['required', 'string', 'max:55'],
            'or_cr_image' => ['required', 'file', 'image', 'max:10240'],
            'license_image' => ['nullable', 'file', 'image', 'max:10240'],
        ], [
            'or_cr_image.required' => 'Vehicle Registration (OR/CR) image is required.',
        ]);

        $user = $request->user();
        $normalizedPlate = strtoupper(trim(preg_replace('/\s+/', ' ', $validated['plate_number'])));
        $compactPlate = preg_replace('/[^A-Z0-9]/', '', $normalizedPlate);

        // Prevent duplicate plate on any account (including same resident)
        $existing = Vehicle::whereRaw('UPPER(REPLACE(REPLACE(plate_number, " ", ""), "-", "")) = ?', [$compactPlate])
            ->first();

        if ($existing) {
            $msg = $existing->user_id === $user->user_id
                ? "Plate number {$normalizedPlate} is already registered on your account."
                : "Plate number {$normalizedPlate} is already registered to another resident account.";
            return response()->json(['message' => $msg], 422);
        }

        // Store required OR/CR image
        $orCrPath = null;
        if ($request->hasFile('or_cr_image')) {
            $file = $request->file('or_cr_image');
            $filename = 'or_cr_' . $user->user_id . '_' . time() . '.' . ($file->getClientOriginalExtension() ?: 'jpg');
            $file->storeAs('img/vehicles/or_cr', $filename, 'public');
            $orCrPath = 'img/vehicles/or_cr/' . $filename;
        }

        // Store optional License / Valid ID image
        $licensePath = null;
        if ($request->hasFile('license_image')) {
            $file = $request->file('license_image');
            $filename = 'lic_' . $user->user_id . '_' . time() . '.' . ($file->getClientOriginalExtension() ?: 'jpg');
            $file->storeAs('img/vehicles/license', $filename, 'public');
            $licensePath = 'img/vehicles/license/' . $filename;
        }

        $isFirstVehicle = Vehicle::where('user_id', $user->user_id)->count() === 0;

        $vehicle = Vehicle::create([
            'user_id' => $user->user_id,
            'plate_number' => $normalizedPlate,
            'car_model' => trim($validated['car_model']),
            'car_color' => trim($validated['car_color']),
            'is_primary' => $isFirstVehicle,
            'or_cr_image' => $orCrPath,
            'license_image' => $licensePath,
            'status' => 'pending',
        ]);

        // Notify admins so they can verify OR/CR and approve gate access
        try {
            GateService::notifyAdmins(
                'New Vehicle Pending OR/CR Verification',
                "{$user->owner_name} submitted a new vehicle: {$vehicle->car_model} ({$vehicle->plate_number}) with OR/CR document for approval.",
                'vehicle_registered'
            );
        } catch (\Throwable $e) {}

        return response()->json([
            'message' => 'Vehicle submitted with OR/CR! It is now pending administrator verification before gate access is enabled.',
            'vehicle' => $vehicle,
            'user' => $user->fresh()->load(['gender', 'vehicles']),
        ], 201);
    }

    public function adminAddVehicle(Request $request, User $resident)
    {
        if ($resident->role !== 'resident' || $resident->is_deleted) {
            return response()->json(['message' => 'Resident not found.'], 404);
        }

        $validated = $request->validate([
            'plate_number' => ['required', 'string', 'max:20'],
            'car_model' => ['required', 'string', 'max:55'],
            'car_color' => ['required', 'string', 'max:55'],
            'is_primary' => ['nullable', 'boolean'],
            'or_cr_image' => ['nullable', 'file', 'image', 'max:10240'],
        ]);

        $normalizedPlate = strtoupper(trim(preg_replace('/\s+/', ' ', $validated['plate_number'])));
        $compactPlate = preg_replace('/[^A-Z0-9]/', '', $normalizedPlate);

        $existing = Vehicle::whereRaw('UPPER(REPLACE(REPLACE(plate_number, " ", ""), "-", "")) = ?', [$compactPlate])
            ->first();
        if ($existing) {
            return response()->json([
                'message' => "Plate number {$normalizedPlate} is already registered.",
            ], 422);
        }

        $orCrPath = null;
        if ($request->hasFile('or_cr_image')) {
            $file = $request->file('or_cr_image');
            $filename = 'or_cr_' . $resident->user_id . '_' . time() . '.' . ($file->getClientOriginalExtension() ?: 'jpg');
            $file->storeAs('img/vehicles/or_cr', $filename, 'public');
            $orCrPath = 'img/vehicles/or_cr/' . $filename;
        }

        $hasVehicles = $resident->vehicles()->count() > 0;
        $isPrimary = !empty($validated['is_primary']) || !$hasVehicles;

        if ($isPrimary) {
            $resident->vehicles()->update(['is_primary' => false]);
        }

        $vehicle = $resident->vehicles()->create([
            'plate_number' => $normalizedPlate,
            'car_model' => trim($validated['car_model']),
            'car_color' => trim($validated['car_color']),
            'is_primary' => $isPrimary,
            'or_cr_image' => $orCrPath,
            'status' => 'approved',
        ]);

        $this->syncPrimaryVehicleToUser($resident);

        return response()->json([
            'message' => "Vehicle {$normalizedPlate} added and approved for {$resident->owner_name}.",
            'vehicle' => $vehicle,
            'resident' => $resident->fresh()->load(['gender', 'vehicles']),
        ], 201);
    }

    public function adminUpdateVehicleStatus(Request $request, User $resident, Vehicle $vehicle)
    {
        if ($resident->role !== 'resident' || $resident->is_deleted || $vehicle->user_id !== $resident->user_id) {
            return response()->json(['message' => 'Vehicle not found for this resident.'], 404);
        }

        $validated = $request->validate([
            'status' => ['required', 'in:approved,pending,rejected,suspended'],
        ]);

        $vehicle->update(['status' => $validated['status']]);
        $this->syncPrimaryVehicleToUser($resident);

        // Notify the resident immediately (also triggers Android FCM push)
        try {
            $statusMessages = [
                'approved' => "Your vehicle {$vehicle->car_model} ({$vehicle->plate_number}) has been approved for automated gate access!",
                'rejected' => "Your vehicle submission ({$vehicle->plate_number}) was rejected. Please re-upload a clear OR/CR or contact the HOA office.",
                'suspended' => "Gate access for your vehicle ({$vehicle->plate_number}) has been temporarily suspended by an administrator.",
            ];
            if (isset($statusMessages[$validated['status']])) {
                \App\Models\Notification::create([
                    'user_id' => $resident->user_id,
                    'title' => 'Vehicle Status Updated',
                    'message' => $statusMessages[$validated['status']],
                    'type' => 'vehicle_status',
                    'is_read' => false,
                ]);
            }
        } catch (\Throwable $e) {}

        return response()->json([
            'message' => "Vehicle {$vehicle->plate_number} status updated to {$validated['status']}.",
            'vehicle' => $vehicle->fresh(),
            'resident' => $resident->fresh()->load(['gender', 'vehicles']),
        ], 200);
    }

    public function adminSetPrimaryVehicle(User $resident, Vehicle $vehicle)
    {
        if ($resident->role !== 'resident' || $resident->is_deleted || $vehicle->user_id !== $resident->user_id) {
            return response()->json(['message' => 'Vehicle not found for this resident.'], 404);
        }

        $resident->vehicles()->update(['is_primary' => false]);
        $vehicle->update(['is_primary' => true]);
        $this->syncPrimaryVehicleToUser($resident);

        return response()->json([
            'message' => "{$vehicle->plate_number} set as primary vehicle.",
            'resident' => $resident->fresh()->load(['gender', 'vehicles']),
        ], 200);
    }

    public function adminDeleteVehicle(User $resident, Vehicle $vehicle)
    {
        if ($resident->role !== 'resident' || $resident->is_deleted || $vehicle->user_id !== $resident->user_id) {
            return response()->json(['message' => 'Vehicle not found for this resident.'], 404);
        }

        $plate = $vehicle->plate_number;
        $wasPrimary = (bool) $vehicle->is_primary;
        $vehicle->delete();

        if ($wasPrimary) {
            $next = $resident->vehicles()->orderBy('vehicle_id')->first();
            if ($next) {
                $next->update(['is_primary' => true]);
            }
        }

        $this->syncPrimaryVehicleToUser($resident);

        return response()->json([
            'message' => "Vehicle {$plate} removed.",
            'resident' => $resident->fresh()->load(['gender', 'vehicles']),
        ], 200);
    }

    private function syncPrimaryVehicleToUser(User $resident): void
    {
        $approvedPrimary = $resident->vehicles()
            ->where(function ($q) {
                $q->whereNull('status')->orWhere('status', 'approved');
            })
            ->orderByDesc('is_primary')
            ->orderBy('vehicle_id')
            ->first();

        if ($approvedPrimary) {
            $resident->update([
                'plate_number' => $approvedPrimary->plate_number,
                'car_model' => $approvedPrimary->car_model,
                'car_color' => $approvedPrimary->car_color,
            ]);
        } else {
            $resident->update([
                'plate_number' => '',
                'car_model' => '',
                'car_color' => '',
            ]);
        }
    }

    public function getDocumentImage(string $type, string $filename)
    {
        $safeName = basename($filename);
        if (empty($safeName)) {
            abort(404, 'Document not found.');
        }

        $folder = in_array($type, ['or_cr', 'orcr'], true) ? 'or_cr' : 'license';

        $candidates = [
            storage_path("app/public/img/vehicles/{$folder}/{$safeName}"),
            storage_path("app/private/public/img/vehicles/{$folder}/{$safeName}"),
            public_path("storage/img/vehicles/{$folder}/{$safeName}"),
            public_path("img/vehicles/{$folder}/{$safeName}"),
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

        abort(404, 'Document not found.');
    }
}
