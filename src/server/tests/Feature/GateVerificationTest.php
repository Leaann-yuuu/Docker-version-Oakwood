<?php

namespace Tests\Feature;

use App\Models\GateLog;
use App\Models\Gender;
use App\Models\User;
use App\Models\Vehicle;
use App\Models\Visitor;
use App\Models\VisitorRequest;
use App\Services\GateService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class GateVerificationTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Gender::firstOrCreate(['gender_id' => 1], ['gender' => 'Male']);
    }

    private function createResident(array $overrides = []): User
    {
        return User::create(array_merge([
            'username' => 'res_'.uniqid(),
            'email' => uniqid().'@oakwood.test',
            'first_name' => 'Maria',
            'last_name' => 'Santos',
            'role' => 'resident',
            'password' => Hash::make('resident123'),
            'gender_id' => 1,
            'birth_date' => '1990-01-01',
            'age' => 36,
            'contact_number' => '09171234567',
            'address' => 'Block 1 Lot 5',
            'is_approved' => true,
            'is_deleted' => false,
        ], $overrides));
    }

    public function test_registered_resident_plate_is_authorized_and_logged(): void
    {
        $resident = $this->createResident([
            'plate_number' => 'ABC1234',
            'car_model' => 'Toyota Vios',
            'car_color' => 'White',
        ]);

        $response = $this->postJson('/api/gate/verify', [
            'plate_number' => 'abc 1234',
            'direction' => 'IN',
        ]);

        $response->assertStatus(200)
            ->assertJsonPath('authorized', true)
            ->assertJsonPath('gate_action', 'OPEN_ENTRANCE');

        $this->assertDatabaseHas('tbl_gate_logs', [
            'user_id' => $resident->user_id,
            'plate_number' => 'ABC1234',
            'direction' => 'IN',
            'status' => 'authorized',
        ]);
    }

    public function test_resident_secondary_vehicle_in_tbl_vehicles_is_authorized(): void
    {
        $resident = $this->createResident(['plate_number' => null]);

        Vehicle::create([
            'user_id' => $resident->user_id,
            'plate_number' => 'XYZ 9876',
            'car_model' => 'Honda Civic',
            'car_color' => 'Black',
            'is_primary' => true,
            'status' => 'approved',
        ]);

        $response = $this->postJson('/api/gate/verify', [
            'plate_number' => 'XYZ9876',
            'direction' => 'IN',
        ]);

        $response->assertStatus(200)
            ->assertJsonPath('authorized', true);
    }

    public function test_unregistered_plate_is_denied_and_logged_as_unauthorized(): void
    {
        $response = $this->postJson('/api/gate/verify', [
            'plate_number' => 'FAKE999',
            'direction' => 'IN',
        ]);

        $response->assertStatus(200)
            ->assertJsonPath('authorized', false)
            ->assertJsonPath('registered', false);

        $this->assertDatabaseHas('tbl_gate_logs', [
            'plate_number' => 'FAKE999',
            'status' => 'unauthorized',
        ]);
    }

    public function test_expired_visitor_pass_is_denied(): void
    {
        $resident = $this->createResident();
        $visitor = Visitor::create([
            'full_name' => 'Expired Guest',
            'contact_number' => '09170001111',
            'vehicle_plate' => 'EXP 4321',
            'vehicle_type' => 'Sedan',
        ]);

        VisitorRequest::create([
            'visitor_id' => $visitor->visitor_id,
            'resident_id' => $resident->user_id,
            'requested_by' => 'resident',
            'visit_date' => now()->subDays(3)->toDateString(),
            'visit_time' => '10:00 AM',
            'purpose' => 'Old Visit',
            'resident_approved' => true,
            'guard_approved' => true,
            'status' => 'CONFIRMED',
        ]);

        $response = $this->postJson('/api/gate/verify', [
            'plate_number' => 'EXP4321',
            'direction' => 'IN',
        ]);

        $response->assertStatus(200)
            ->assertJsonPath('authorized', false);
    }

    public function test_denied_visitor_pass_is_blocked(): void
    {
        $resident = $this->createResident();
        $visitor = Visitor::create([
            'full_name' => 'Denied Guest',
            'contact_number' => '09170002222',
            'vehicle_plate' => 'DND 5555',
            'vehicle_type' => 'SUV',
        ]);

        VisitorRequest::create([
            'visitor_id' => $visitor->visitor_id,
            'resident_id' => $resident->user_id,
            'requested_by' => 'resident',
            'visit_date' => now()->toDateString(),
            'visit_time' => '2:00 PM',
            'purpose' => 'Delivery',
            'resident_approved' => true,
            'guard_approved' => false,
            'status' => 'DENIED',
        ]);

        $response = $this->postJson('/api/gate/verify', [
            'plate_number' => 'DND5555',
            'direction' => 'IN',
        ]);

        $response->assertStatus(200)
            ->assertJsonPath('authorized', false);

        $this->assertEquals(1, GateLog::where('plate_number', 'DND5555')->where('status', 'unauthorized')->count());
    }

    public function test_anti_passback_blocks_duplicate_entry_until_vehicle_exits(): void
    {
        $this->createResident([
            'plate_number' => 'APB1234',
            'car_model' => 'Toyota Fortuner',
            'car_color' => 'Silver',
        ]);

        // 1. First entry (IN) succeeds
        $this->postJson('/api/gate/verify', [
            'plate_number' => 'APB1234',
            'direction' => 'IN',
        ])->assertStatus(200)
            ->assertJsonPath('authorized', true)
            ->assertJsonPath('already_inside', false);

        // Authorized plates list reflects is_inside = true
        $whitelist = GateService::getAuthorizedPlates();
        $this->assertTrue($whitelist['plates']['APB1234']['is_inside']);

        // 2. Second entry (IN) without exiting is blocked by anti-passback
        $this->postJson('/api/gate/verify', [
            'plate_number' => 'APB 1234',
            'direction' => 'IN',
        ])->assertStatus(200)
            ->assertJsonPath('authorized', false)
            ->assertJsonPath('already_inside', true)
            ->assertJsonPath('denial_reason', 'already_inside');

        // 3. Vehicle exits (OUT) -> succeeds and clears inside state
        $this->postJson('/api/gate/verify', [
            'plate_number' => 'APB1234',
            'direction' => 'OUT',
        ])->assertStatus(200)
            ->assertJsonPath('authorized', true);

        $whitelistAfterExit = GateService::getAuthorizedPlates();
        $this->assertFalse($whitelistAfterExit['plates']['APB1234']['is_inside']);

        // 4. Vehicle can now enter (IN) again!
        $this->postJson('/api/gate/verify', [
            'plate_number' => 'APB1234',
            'direction' => 'IN',
        ])->assertStatus(200)
            ->assertJsonPath('authorized', true)
            ->assertJsonPath('already_inside', false);
    }

    public function test_anti_passback_also_applies_to_visitor_passes(): void
    {
        $resident = $this->createResident();
        $visitor = Visitor::create([
            'full_name' => 'Repeat Visitor',
            'contact_number' => '09175554444',
            'vehicle_plate' => 'VIS 7777',
            'vehicle_type' => 'Sedan',
        ]);

        VisitorRequest::create([
            'visitor_id' => $visitor->visitor_id,
            'resident_id' => $resident->user_id,
            'requested_by' => 'resident',
            'visit_date' => now()->toDateString(),
            'visit_time' => '10:00 AM',
            'purpose' => 'Family Visit',
            'resident_approved' => true,
            'guard_approved' => true,
            'status' => 'CONFIRMED',
        ]);

        // First IN -> allowed
        $this->postJson('/api/gate/verify', [
            'plate_number' => 'VIS7777',
            'direction' => 'IN',
        ])->assertJsonPath('authorized', true);

        // Second IN without OUT -> blocked
        $this->postJson('/api/gate/verify', [
            'plate_number' => 'VIS7777',
            'direction' => 'IN',
        ])->assertJsonPath('authorized', false)
            ->assertJsonPath('already_inside', true);

        // OUT -> allowed
        $this->postJson('/api/gate/verify', [
            'plate_number' => 'VIS7777',
            'direction' => 'OUT',
        ])->assertJsonPath('authorized', true);

        // Re-entry IN -> allowed again
        $this->postJson('/api/gate/verify', [
            'plate_number' => 'VIS7777',
            'direction' => 'IN',
        ])->assertJsonPath('authorized', true);
    }
}
