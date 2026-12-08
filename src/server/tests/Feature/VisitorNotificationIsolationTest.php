<?php

namespace Tests\Feature;

use App\Models\DeviceToken;
use App\Models\Gender;
use App\Models\Notification;
use App\Models\User;
use App\Models\Visitor;
use App\Models\VisitorRequest;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class VisitorNotificationIsolationTest extends TestCase
{
    use RefreshDatabase;

    private User $homeownerA;
    private User $homeownerB;
    private User $guard;

    protected function setUp(): void
    {
        parent::setUp();
        Gender::firstOrCreate(['gender_id' => 1], ['gender' => 'Male']);

        $this->homeownerA = User::create([
            'username' => 'homeowner_a',
            'email' => 'homeowner_a@oakwood.test',
            'first_name' => 'Juan',
            'last_name' => 'Santos',
            'role' => 'resident',
            'password' => 'password123',
            'gender_id' => 1,
            'birth_date' => '1990-01-01',
            'age' => 36,
            'contact_number' => '09171110001',
            'address' => 'Block 1 Lot 1',
            'is_approved' => 1,
            'is_deleted' => 0,
        ]);

        $this->homeownerB = User::create([
            'username' => 'homeowner_b',
            'email' => 'homeowner_b@oakwood.test',
            'first_name' => 'Maria',
            'last_name' => 'Reyes',
            'role' => 'resident',
            'password' => 'password123',
            'gender_id' => 1,
            'birth_date' => '1992-02-02',
            'age' => 34,
            'contact_number' => '09171110002',
            'address' => 'Block 2 Lot 2',
            'is_approved' => 1,
            'is_deleted' => 0,
        ]);

        $this->guard = User::create([
            'username' => 'guard_isolation',
            'email' => 'guard_iso@oakwood.test',
            'first_name' => 'Pedro',
            'last_name' => 'Bantay',
            'role' => 'security_guard',
            'password' => 'password123',
            'gender_id' => 1,
            'birth_date' => '1988-03-03',
            'age' => 38,
            'contact_number' => '09171110003',
            'address' => 'Main Gate',
            'is_approved' => 1,
            'is_deleted' => 0,
        ]);
    }

    public function test_walkin_visitor_notifies_only_target_homeowner(): void
    {
        Sanctum::actingAs($this->guard);

        $this->postJson('/api/visitor/guard-create', [
            'full_name' => 'Delivery Rider',
            'contact_number' => '09180001111',
            'resident_id' => $this->homeownerA->user_id,
            'visit_date' => now()->toDateString(),
            'visit_time' => '10:00 AM',
            'purpose' => 'Parcel Delivery',
            'vehicle_plate' => 'VIS100',
            'vehicle_type' => 'Motorcycle',
        ])->assertCreated();

        $this->assertEquals(1, Notification::where('user_id', $this->homeownerA->user_id)->count());
        $this->assertEquals(0, Notification::where('user_id', $this->homeownerB->user_id)->count());
    }

    public function test_visitor_gate_entry_notifies_only_host_homeowner(): void
    {
        $visitor = Visitor::create([
            'full_name' => 'Guest One',
            'contact_number' => '09180002222',
            'vehicle_plate' => 'VIS202',
            'vehicle_type' => 'Sedan',
        ]);

        VisitorRequest::create([
            'visitor_id' => $visitor->visitor_id,
            'resident_id' => $this->homeownerA->user_id,
            'guard_id' => $this->guard->user_id,
            'requested_by' => 'resident',
            'visit_date' => now()->toDateString(),
            'visit_end_date' => now()->toDateString(),
            'visit_time' => '09:00 AM',
            'purpose' => 'Family Visit',
            'status' => 'APPROVED',
        ]);

        $this->postJson('/api/gate/verify', [
            'plate_number' => 'VIS202',
            'direction' => 'IN',
        ])->assertOk()->assertJsonPath('authorized', true);

        $this->assertEquals(1, Notification::where('user_id', $this->homeownerA->user_id)->count());
        $this->assertEquals(0, Notification::where('user_id', $this->homeownerB->user_id)->count());
    }

    public function test_guard_review_of_visitor_request_notifies_only_host_homeowner(): void
    {
        $visitor = Visitor::create([
            'full_name' => 'Guest Two',
            'contact_number' => '09180003333',
            'vehicle_plate' => 'VIS303',
            'vehicle_type' => 'SUV',
        ]);

        $req = VisitorRequest::create([
            'visitor_id' => $visitor->visitor_id,
            'resident_id' => $this->homeownerA->user_id,
            'requested_by' => 'resident',
            'visit_date' => now()->toDateString(),
            'visit_time' => '02:00 PM',
            'purpose' => 'Repair',
            'status' => 'PENDING',
        ]);

        Sanctum::actingAs($this->guard);

        $this->putJson("/api/visitor/guard-review/{$req->request_id}", [
            'decision' => 'APPROVED',
        ])->assertOk();

        $this->assertEquals(1, Notification::where('user_id', $this->homeownerA->user_id)->count());
        $this->assertEquals(0, Notification::where('user_id', $this->homeownerB->user_id)->count());
    }

    public function test_device_token_rebinds_cleanly_between_homeowners(): void
    {
        $sharedToken = 'fcm-shared-device-token-123';

        Sanctum::actingAs($this->homeownerA);
        $this->postJson('/api/device-token', [
            'fcm_token' => $sharedToken,
            'platform' => 'android',
        ])->assertOk();

        Sanctum::actingAs($this->homeownerB);
        $this->postJson('/api/device-token', [
            'fcm_token' => $sharedToken,
            'platform' => 'android',
        ])->assertOk();

        $this->assertEquals(0, DeviceToken::where('user_id', $this->homeownerA->user_id)->count());
        $this->assertEquals(1, DeviceToken::where('user_id', $this->homeownerB->user_id)->count());
    }
}
