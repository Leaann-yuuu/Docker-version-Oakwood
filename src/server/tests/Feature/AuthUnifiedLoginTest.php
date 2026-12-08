<?php

namespace Tests\Feature;

use App\Models\Gender;
use App\Models\Notification;
use App\Models\SystemStatus;
use App\Models\User;
use App\Models\Vehicle;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AuthUnifiedLoginTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Gender::firstOrCreate(['gender_id' => 1], ['gender' => 'Male']);
    }

    private function createUser(array $overrides = []): User
    {
        return User::create(array_merge([
            'username' => 'user_'.uniqid(),
            'email' => uniqid().'@oakwood.test',
            'first_name' => 'Test',
            'last_name' => 'User',
            'role' => 'resident',
            'password' => Hash::make('secret123'),
            'gender_id' => 1,
            'birth_date' => '1995-05-01',
            'age' => 30,
            'is_approved' => true,
            'is_deleted' => false,
        ], $overrides));
    }

    public function test_admin_can_login_through_unified_login_endpoint(): void
    {
        $this->createUser([
            'username' => 'admin_test',
            'role' => 'admin',
        ]);

        $response = $this->postJson('/api/auth/login', [
            'username' => 'admin_test',
            'password' => 'secret123',
        ]);

        $response->assertStatus(200)
            ->assertJsonPath('user.username', 'admin_test')
            ->assertJsonPath('user.role', 'admin')
            ->assertJsonStructure(['user', 'token']);
    }

    public function test_security_guard_can_login_through_unified_login_endpoint(): void
    {
        $this->createUser([
            'username' => 'guard_test',
            'role' => 'security_guard',
        ]);

        $response = $this->postJson('/api/auth/login', [
            'username' => 'guard_test',
            'password' => 'secret123',
        ]);

        $response->assertStatus(200)
            ->assertJsonPath('user.username', 'guard_test')
            ->assertJsonPath('user.role', 'security_guard')
            ->assertJsonStructure(['user', 'token']);
    }

    public function test_resident_can_login_through_unified_login_endpoint(): void
    {
        $this->createUser([
            'username' => 'resident_test',
            'role' => 'resident',
        ]);

        $response = $this->postJson('/api/auth/login', [
            'username' => 'resident_test',
            'password' => 'secret123',
        ]);

        $response->assertStatus(200)
            ->assertJsonPath('user.username', 'resident_test')
            ->assertJsonPath('user.role', 'resident')
            ->assertJsonStructure(['user', 'token']);
    }

    public function test_unapproved_account_is_blocked_from_login(): void
    {
        $this->createUser([
            'username' => 'pending_guard',
            'role' => 'security_guard',
            'is_approved' => false,
        ]);

        $response = $this->postJson('/api/auth/login', [
            'username' => 'pending_guard',
            'password' => 'secret123',
        ]);

        $response->assertStatus(403)
            ->assertJsonFragment(['message' => 'Your account is pending approval by the administrator.']);
    }

    public function test_invalid_password_returns_401(): void
    {
        $this->createUser([
            'username' => 'valid_admin',
            'role' => 'admin',
        ]);

        $response = $this->postJson('/api/auth/login', [
            'username' => 'valid_admin',
            'password' => 'wrong_password',
        ]);

        $response->assertStatus(401);
    }

    public function test_role_based_access_control_enforces_route_permissions(): void
    {
        $resident = $this->createUser(['role' => 'resident']);
        $guard = $this->createUser(['role' => 'security_guard']);
        $admin = $this->createUser(['role' => 'admin']);

        // Resident cannot access admin/guard dashboard
        Sanctum::actingAs($resident);
        $this->getJson('/api/dashboard/overview')->assertStatus(403);

        // Guard can access dashboard overview but cannot create users (admin-only)
        Sanctum::actingAs($guard);
        $this->getJson('/api/dashboard/overview')->assertStatus(200);
        $this->postJson('/api/user/storeUser', [])->assertStatus(403);

        // Admin can access dashboard overview
        Sanctum::actingAs($admin);
        $this->getJson('/api/dashboard/overview')->assertStatus(200);
    }

    public function test_realtime_sse_endpoint_requires_auth_and_streams_unread_count(): void
    {
        $this->get('/api/events/stream?once=1')->assertStatus(401);

        $admin = $this->createUser(['role' => 'admin']);
        $token = $admin->createToken('sse')->plainTextToken;

        SystemStatus::create([
            'gate_status' => 'closed',
            'camera_status' => 'online',
            'entrance_camera_status' => 'online',
            'exit_camera_status' => 'offline',
            'sensor_status' => 'online',
            'camera_stream_url' => 'rtsp://example/stream2',
            'entrance_camera_stream_url' => 'rtsp://example/stream2',
            'exit_camera_stream_url' => 'rtsp://example/stream2',
        ]);

        Notification::create([
            'user_id' => $admin->user_id,
            'title' => 'Gate Alert',
            'message' => 'Test unread notification',
            'type' => 'gate_alert',
            'is_read' => false,
        ]);

        $response = $this->get('/api/events/stream?once=1&token='.urlencode($token));
        $response->assertStatus(200);
        $this->assertStringContainsString('text/event-stream', (string) $response->headers->get('Content-Type'));

        $body = $response->streamedContent();
        $this->assertStringContainsString('event: update', $body);
        $this->assertStringContainsString('"unread_notifications":1', $body);
        $this->assertStringContainsString('"gate_status":"closed"', $body);
    }

    public function test_registration_approval_notification_never_exposes_plain_password(): void
    {
        $admin = $this->createUser(['role' => 'admin']);
        $pending = $this->createUser([
            'username' => 'newres01',
            'role' => 'resident',
            'is_approved' => false,
        ]);

        $notif = Notification::create([
            'user_id' => $admin->user_id,
            'title' => 'New Registration Pending Approval',
            'type' => 'registration_approval',
            'is_read' => false,
            'message' => json_encode([
                'target_user_id' => $pending->user_id,
                'username' => 'newres01',
                'plain_password' => 'TopSecretPass99',
                'email' => $pending->email,
                'role' => 'resident',
            ]),
        ]);

        Sanctum::actingAs($admin);

        $listRes = $this->getJson('/api/notification')->assertStatus(200);
        $this->assertStringNotContainsString('TopSecretPass99', $listRes->getContent());
        $this->assertStringNotContainsString('plain_password', $listRes->getContent());

        $showRes = $this->getJson('/api/notification/' . $notif->notification_id)->assertStatus(200);
        $this->assertStringNotContainsString('TopSecretPass99', $showRes->getContent());
        $this->assertStringNotContainsString('plain_password', $showRes->getContent());
    }

    public function test_mobile_resident_can_register_without_car_when_valid_id_and_terms_provided(): void
    {
        Storage::fake('public');
        $admin = $this->createUser(['role' => 'admin']);

        $validId = UploadedFile::fake()->create('valid_id.jpg', 50, 'image/jpeg');

        $response = $this->post('/api/auth/resident/register', [
            'first_name' => 'Ana',
            'last_name' => 'Reyes',
            'gender' => 1,
            'birth_date' => '1998-04-12',
            'email' => 'ana.reyes@oakwood.test',
            'contact_number' => '09171234567',
            'registration_source' => 'mobile',
            'accepted_terms' => '1',
            'valid_id_image' => $validId,
        ], ['Accept' => 'application/json']);

        $response->assertStatus(201);

        $userId = $response->json('user.user_id');
        $this->assertEquals(0, Vehicle::where('user_id', $userId)->count());

        $notif = Notification::where('user_id', $admin->user_id)
            ->where('type', 'registration_approval')
            ->latest('notification_id')
            ->first();
        $this->assertNotNull($notif);
        $payload = json_decode($notif->message, true);
        $this->assertNull($payload['plate_number']);
        $this->assertNull($payload['or_cr_image']);
        $this->assertNotEmpty($payload['valid_id_image']);
    }

    public function test_mobile_resident_registration_requires_valid_id_and_terms(): void
    {
        $base = [
            'first_name' => 'Ben',
            'last_name' => 'Cruz',
            'gender' => 1,
            'birth_date' => '1996-02-20',
            'email' => 'ben.cruz@oakwood.test',
            'contact_number' => '09179998888',
            'registration_source' => 'mobile',
        ];

        // Missing accepted_terms -> 422
        $this->postJson('/api/auth/resident/register', $base)
            ->assertStatus(422)
            ->assertJsonValidationErrors(['accepted_terms']);

        // Accepted terms but missing valid_id_image -> 422
        $this->postJson('/api/auth/resident/register', array_merge($base, [
            'accepted_terms' => '1',
        ]))
            ->assertStatus(422)
            ->assertJsonValidationErrors(['valid_id_image']);
    }
}
