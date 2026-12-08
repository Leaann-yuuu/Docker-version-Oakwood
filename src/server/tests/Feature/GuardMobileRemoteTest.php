<?php

namespace Tests\Feature;

use App\Models\ActivityLog;
use App\Models\GateLog;
use App\Models\Gender;
use App\Models\SystemStatus;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class GuardMobileRemoteTest extends TestCase
{
    use RefreshDatabase;

    private User $guard;
    private User $resident;
    private User $admin;

    protected function setUp(): void
    {
        parent::setUp();
        Gender::firstOrCreate(['gender_id' => 1], ['gender' => 'Male']);

        $this->guard = User::create([
            'username' => 'guard_remote_test',
            'email' => 'guard_remote@oakwood.test',
            'first_name' => 'Cardo',
            'last_name' => 'Dalisay',
            'role' => 'security_guard',
            'password' => 'password123',
            'gender_id' => 1,
            'birth_date' => '1990-01-01',
            'age' => 36,
            'contact_number' => '09172220001',
            'address' => 'Guardhouse',
            'is_approved' => 1,
            'is_deleted' => 0,
        ]);

        $this->resident = User::create([
            'username' => 'resident_remote_test',
            'email' => 'resident_remote@oakwood.test',
            'first_name' => 'Juan',
            'last_name' => 'Dela Cruz',
            'role' => 'resident',
            'password' => 'password123',
            'gender_id' => 1,
            'birth_date' => '1992-01-01',
            'age' => 34,
            'contact_number' => '09172220002',
            'address' => 'Block 1 Lot 2',
            'is_approved' => 1,
            'is_deleted' => 0,
        ]);

        $this->admin = User::create([
            'username' => 'admin_remote_test',
            'email' => 'admin_remote@oakwood.test',
            'first_name' => 'System',
            'last_name' => 'Admin',
            'role' => 'admin',
            'password' => 'password123',
            'gender_id' => 1,
            'birth_date' => '1988-01-01',
            'age' => 38,
            'contact_number' => '09172220003',
            'address' => 'Admin Office',
            'is_approved' => 1,
            'is_deleted' => 0,
        ]);
    }

    public function test_security_guard_can_trigger_mobile_gate_remote_and_logs_audit(): void
    {
        Sanctum::actingAs($this->guard);

        $response = $this->postJson('/api/gate/guard-remote', [
            'gate' => 'entrance',
            'action' => 'open_cycle',
            'reason' => 'Delivery / Courier',
            'plate_number' => 'ABC1234',
        ]);

        $response->assertOk()
            ->assertJsonPath('gate', 'entrance')
            ->assertJsonPath('action', 'open_cycle')
            ->assertJsonPath('gate_status', 'open');

        $this->assertEquals('open', SystemStatus::current()->gate_status);
        $this->assertEquals(1, GateLog::where('car_model', 'Guard Mobile Remote')->where('plate_number', 'ABC1234')->count());
        $this->assertEquals(1, ActivityLog::where('event_type', 'guard_mobile_gate_remote')->where('user_id', $this->guard->user_id)->count());
    }

    public function test_resident_cannot_use_guard_mobile_gate_remote(): void
    {
        Sanctum::actingAs($this->resident);

        $this->postJson('/api/gate/guard-remote', [
            'gate' => 'entrance',
            'action' => 'open_cycle',
        ])->assertForbidden();
    }

    public function test_admin_is_blocked_from_guard_only_mobile_gate_remote(): void
    {
        Sanctum::actingAs($this->admin);

        $this->postJson('/api/gate/guard-remote', [
            'gate' => 'entrance',
            'action' => 'open_cycle',
        ])->assertForbidden();
    }

    public function test_unauthenticated_user_cannot_use_guard_mobile_gate_remote(): void
    {
        $this->postJson('/api/gate/guard-remote', [
            'gate' => 'entrance',
            'action' => 'open_cycle',
        ])->assertUnauthorized();
    }
}
