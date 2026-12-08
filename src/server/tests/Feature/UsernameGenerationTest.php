<?php

namespace Tests\Feature;

use App\Models\Gender;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Mail;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class UsernameGenerationTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Mail::fake();
        Gender::firstOrCreate(['gender_id' => 1], ['gender' => 'Male']);
    }

    private function residentPayload(array $overrides = []): array
    {
        return array_merge([
            'first_name' => 'Juan',
            'last_name' => 'Santos',
            'gender' => 1,
            'birth_date' => '1995-05-15',
            'email' => uniqid('res_').'@oakwood.test',
            'contact_number' => '09171234567',
        ], $overrides);
    }

    public function test_auto_generates_clean_firstname_dot_lastname_without_random_digits(): void
    {
        $response = $this->postJson('/api/auth/resident/register', $this->residentPayload());

        $response->assertStatus(201)
            ->assertJsonPath('user.username', 'juan.santos');
    }

    public function test_collision_falls_back_to_middle_initial_then_sequential_numbers(): void
    {
        // 1st Juan Santos -> juan.santos
        $this->postJson('/api/auth/resident/register', $this->residentPayload())
            ->assertStatus(201)
            ->assertJsonPath('user.username', 'juan.santos');

        // 2nd Juan Miguel Santos -> juan.m.santos
        $this->postJson('/api/auth/resident/register', $this->residentPayload([
            'middle_name' => 'Miguel',
        ]))
            ->assertStatus(201)
            ->assertJsonPath('user.username', 'juan.m.santos');

        // 3rd Juan Santos (no middle name) -> juan.santos2
        $this->postJson('/api/auth/resident/register', $this->residentPayload())
            ->assertStatus(201)
            ->assertJsonPath('user.username', 'juan.santos2');

        // 4th Juan Miguel Santos (middle initial also taken) -> juan.santos3
        $this->postJson('/api/auth/resident/register', $this->residentPayload([
            'middle_name' => 'Miguel',
        ]))
            ->assertStatus(201)
            ->assertJsonPath('user.username', 'juan.santos3');
    }

    public function test_accented_and_multi_word_names_normalize_cleanly(): void
    {
        $response = $this->postJson('/api/auth/resident/register', $this->residentPayload([
            'first_name' => 'José María',
            'last_name' => 'Dela Cruz',
        ]));

        $response->assertStatus(201)
            ->assertJsonPath('user.username', 'josemaria.delacruz');
    }

    public function test_short_names_succeed_without_random_padding(): void
    {
        $response = $this->postJson('/api/auth/resident/register', $this->residentPayload([
            'first_name' => 'Bo',
            'last_name' => 'Li',
        ]));

        $response->assertStatus(201)
            ->assertJsonPath('user.username', 'bo.li');
    }

    public function test_custom_preferred_username_is_normalized_and_saved(): void
    {
        $response = $this->postJson('/api/auth/resident/register', $this->residentPayload([
            'username' => '  Juan.Oakwood  ',
        ]));

        $response->assertStatus(201)
            ->assertJsonPath('user.username', 'juan.oakwood');
    }

    public function test_blank_custom_username_falls_back_to_clean_auto_generation(): void
    {
        $response = $this->postJson('/api/auth/resident/register', $this->residentPayload([
            'first_name' => 'Maria',
            'last_name' => 'Clara',
            'username' => '   ',
        ]));

        $response->assertStatus(201)
            ->assertJsonPath('user.username', 'maria.clara');
    }

    public function test_duplicate_or_invalid_custom_username_returns_422(): void
    {
        $this->postJson('/api/auth/resident/register', $this->residentPayload([
            'username' => 'juan.custom',
        ]))->assertStatus(201);

        // Duplicate (even with different casing)
        $this->postJson('/api/auth/resident/register', $this->residentPayload([
            'username' => 'JUAN.CUSTOM',
        ]))
            ->assertStatus(422)
            ->assertJsonValidationErrors(['username']);

        // Spaces / invalid characters
        $this->postJson('/api/auth/resident/register', $this->residentPayload([
            'username' => 'juan santos!',
        ]))
            ->assertStatus(422)
            ->assertJsonValidationErrors(['username']);
    }

    public function test_security_guard_and_admin_registration_use_clean_usernames(): void
    {
        $this->postJson('/api/auth/security-guard/register', [
            'first_name' => 'Pedro',
            'last_name' => 'Penduko',
            'gender' => 1,
            'birth_date' => '1992-01-10',
            'email' => 'pedro.guard@oakwood.test',
        ])
            ->assertStatus(201)
            ->assertJsonPath('user.username', 'pedro.penduko');

        $this->postJson('/api/auth/admin/register', [
            'first_name' => 'Elena',
            'last_name' => 'Reyes',
            'gender' => 1,
            'birth_date' => '1988-08-20',
            'email' => 'elena.admin@oakwood.test',
        ])
            ->assertStatus(201)
            ->assertJsonPath('user.username', 'elena.reyes');
    }

    public function test_admin_store_user_allows_human_friendly_usernames_longer_than_12_chars(): void
    {
        $admin = User::create([
            'username' => 'super.admin',
            'email' => 'admin@oakwood.test',
            'first_name' => 'Super',
            'last_name' => 'Admin',
            'role' => 'admin',
            'password' => 'secret123',
            'gender_id' => 1,
            'birth_date' => '1985-01-01',
            'age' => 40,
            'is_approved' => true,
            'is_deleted' => false,
        ]);

        Sanctum::actingAs($admin);

        $this->postJson('/api/user/storeUser', [
            'first_name' => 'Alexander',
            'middle_name' => null,
            'last_name' => 'Villanueva',
            'suffix_name' => null,
            'gender' => 1,
            'birth_date' => '1994-03-10',
            'username' => 'alexander.villanueva',
            'password' => 'secret123',
            'password_confirmation' => 'secret123',
        ])->assertStatus(200);

        $this->assertDatabaseHas('tbl_users', [
            'username' => 'alexander.villanueva',
            'role' => 'security_guard',
        ]);
    }
}
