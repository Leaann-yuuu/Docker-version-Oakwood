<?php

namespace Tests\Feature;

use App\Models\Gender;
use App\Models\Notification;
use App\Models\User;
use App\Models\Visitor;
use App\Models\VisitorRequest;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class HoaOperationsTest extends TestCase
{
    use RefreshDatabase;

    private User $admin;
    private User $guard;
    private User $residentA;
    private User $residentB;

    protected function setUp(): void
    {
        parent::setUp();
        Gender::firstOrCreate(['gender_id' => 1], ['gender' => 'Male']);

        $this->admin = User::create([
            'username' => 'hoa_admin_test',
            'email' => 'hoa_admin@oakwood.test',
            'first_name' => 'Hoa',
            'last_name' => 'Admin',
            'role' => 'admin',
            'password' => 'password123',
            'gender_id' => 1,
            'birth_date' => '1985-01-01',
            'age' => 41,
            'contact_number' => '09173330001',
            'address' => 'HOA Office',
            'is_approved' => 1,
            'is_deleted' => 0,
        ]);

        $this->guard = User::create([
            'username' => 'hoa_guard_test',
            'email' => 'hoa_guard@oakwood.test',
            'first_name' => 'Guard',
            'last_name' => 'Cruz',
            'role' => 'security_guard',
            'password' => 'password123',
            'gender_id' => 1,
            'birth_date' => '1990-01-01',
            'age' => 36,
            'contact_number' => '09173330002',
            'address' => 'Main Gate',
            'is_approved' => 1,
            'is_deleted' => 0,
        ]);

        $this->residentA = User::create([
            'username' => 'hoa_res_a',
            'email' => 'hoa_res_a@oakwood.test',
            'first_name' => 'Alice',
            'last_name' => 'Reyes',
            'role' => 'resident',
            'password' => 'password123',
            'gender_id' => 1,
            'birth_date' => '1992-01-01',
            'age' => 34,
            'contact_number' => '09173330003',
            'address' => 'Block 1 Lot 5',
            'plate_number' => 'HOA1111',
            'car_model' => 'Sedan',
            'car_color' => 'White',
            'is_approved' => 1,
            'is_deleted' => 0,
        ]);

        $this->residentB = User::create([
            'username' => 'hoa_res_b',
            'email' => 'hoa_res_b@oakwood.test',
            'first_name' => 'Bob',
            'last_name' => 'Tan',
            'role' => 'resident',
            'password' => 'password123',
            'gender_id' => 1,
            'birth_date' => '1993-01-01',
            'age' => 33,
            'contact_number' => '09173330004',
            'address' => 'Block 2 Lot 8',
            'plate_number' => 'HOA2222',
            'car_model' => 'SUV',
            'car_color' => 'Black',
            'is_approved' => 0, // Suspended
            'is_deleted' => 0,
        ]);
    }

    public function test_admin_can_suspend_and_reactivate_resident_gate_access(): void
    {
        Sanctum::actingAs($this->admin);

        // Suspend residentA
        $this->putJson("/api/resident/{$this->residentA->user_id}/toggle-status", [
            'is_approved' => false,
        ])->assertOk();

        // Plate HOA1111 must be denied while suspended
        $this->postJson('/api/gate/verify', [
            'plate_number' => 'HOA1111',
            'direction' => 'IN',
        ])->assertOk()->assertJsonPath('authorized', false);

        // Reactivate residentA
        $this->putJson("/api/resident/{$this->residentA->user_id}/toggle-status", [
            'is_approved' => true,
        ])->assertOk();

        // Plate HOA1111 works again
        $this->postJson('/api/gate/verify', [
            'plate_number' => 'HOA1111',
            'direction' => 'IN',
        ])->assertOk()->assertJsonPath('authorized', true);
    }

    public function test_admin_can_broadcast_hoa_announcement_to_active_residents_only(): void
    {
        Sanctum::actingAs($this->admin);

        $this->postJson('/api/announcements', [
            'title' => 'Water Interruption Advisory',
            'message' => 'Scheduled tank cleaning tomorrow 8 AM - 12 PM.',
            'priority' => 'warning',
        ])->assertCreated()->assertJsonPath('notified_count', 1);

        $this->assertEquals(1, Notification::where('user_id', $this->residentA->user_id)->where('type', 'hoa_announcement')->count());
        $this->assertEquals(0, Notification::where('user_id', $this->residentB->user_id)->where('type', 'hoa_announcement')->count());

        Sanctum::actingAs($this->residentA);
        $this->getJson('/api/announcements')
            ->assertOk()
            ->assertJsonFragment(['title' => 'Water Interruption Advisory']);
    }

    public function test_visitor_qr_pass_verifies_valid_pass_and_blocks_tampered_or_expired(): void
    {
        $visitor = Visitor::create([
            'full_name' => 'Courier Rider',
            'contact_number' => '09180009999',
            'vehicle_plate' => 'MOTO88',
            'vehicle_type' => 'Motorcycle',
        ]);

        $req = VisitorRequest::create([
            'visitor_id' => $visitor->visitor_id,
            'resident_id' => $this->residentA->user_id,
            'guard_id' => $this->guard->user_id,
            'requested_by' => 'resident',
            'visit_date' => now()->toDateString(),
            'visit_end_date' => now()->toDateString(),
            'visit_time' => '10:00 AM',
            'purpose' => 'Parcel',
            'status' => 'APPROVED',
        ]);

        $qrCode = $req->qr_code_payload;
        $this->assertNotEmpty($qrCode);

        Sanctum::actingAs($this->guard);

        // Tampered signature must return 403
        $this->postJson('/api/visitor/verify-qr', [
            'qr_code' => "OAKWOOD-VP:{$req->request_id}:DEADBEEF00",
        ])->assertForbidden();

        // Valid QR pass verifies & notifies ONLY residentA
        $this->postJson('/api/visitor/verify-qr', [
            'qr_code' => $qrCode,
            'open_gate' => true,
        ])->assertOk()->assertJsonPath('valid', true)->assertJsonPath('gate_opened', true);

        $this->assertEquals(1, Notification::where('user_id', $this->residentA->user_id)->where('type', 'visitor_access')->count());
        $this->assertEquals(0, Notification::where('user_id', $this->residentB->user_id)->count());

        // Expired pass must return 422
        $req->update([
            'visit_date' => now()->subDays(3)->toDateString(),
            'visit_end_date' => now()->subDays(2)->toDateString(),
        ]);
        $expiredQr = $req->fresh()->qr_code_payload;
        $this->postJson('/api/visitor/verify-qr', [
            'qr_code' => $expiredQr,
        ])->assertStatus(422);
    }

    public function test_non_admin_cannot_suspend_resident_or_broadcast_announcement(): void
    {
        Sanctum::actingAs($this->guard);
        $this->putJson("/api/resident/{$this->residentA->user_id}/toggle-status", ['is_approved' => false])->assertForbidden();
        $this->postJson('/api/announcements', ['title' => 'Test', 'message' => 'Test'])->assertForbidden();

        Sanctum::actingAs($this->residentA);
        $this->putJson("/api/resident/{$this->residentB->user_id}/toggle-status", ['is_approved' => true])->assertForbidden();
        $this->postJson('/api/announcements', ['title' => 'Test', 'message' => 'Test'])->assertForbidden();
    }
}
