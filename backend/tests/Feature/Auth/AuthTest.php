<?php

namespace Tests\Feature\Auth;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AuthTest extends TestCase
{
    use RefreshDatabase;

    public function test_login_succeeds_and_returns_token_and_user(): void
    {
        $departmentId = DB::table('departments')->insertGetId([
            'name' => 'Comptabilité',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $user = User::factory()->create([
            'email' => 'employe@entreprise.example',
            'matricule' => 'EMP-001',
            'department_id' => $departmentId,
        ]);

        $response = $this->postJson('/api/v1/auth/login', [
            'email' => 'employe@entreprise.example',
            'password' => 'password',
        ]);

        $response->assertOk()
            ->assertJsonPath('data.user.id', $user->id)
            ->assertJsonPath('data.user.email', 'employe@entreprise.example')
            ->assertJsonPath('data.user.role', 'employee')
            ->assertJsonPath('data.user.matricule', 'EMP-001')
            ->assertJsonPath('data.user.department.id', $departmentId)
            ->assertJsonPath('data.user.department.name', 'Comptabilité')
            ->assertJsonPath('data.user.is_active', true);

        $this->assertNotEmpty($response->json('data.token'));
    }

    public function test_login_with_wrong_password_is_rejected(): void
    {
        User::factory()->create(['email' => 'employe@entreprise.example']);

        $this->postJson('/api/v1/auth/login', [
            'email' => 'employe@entreprise.example',
            'password' => 'mauvais-mot-de-passe',
        ])->assertUnprocessable()->assertJsonValidationErrors('email');
    }

    public function test_login_with_inactive_account_is_forbidden(): void
    {
        User::factory()->inactive()->create(['email' => 'employe@entreprise.example']);

        $this->postJson('/api/v1/auth/login', [
            'email' => 'employe@entreprise.example',
            'password' => 'password',
        ])->assertForbidden();
    }

    public function test_me_requires_authentication(): void
    {
        $this->getJson('/api/v1/auth/me')->assertUnauthorized();
    }

    public function test_me_returns_connected_user(): void
    {
        $user = User::factory()->create();
        Sanctum::actingAs($user);

        $this->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('data.id', $user->id)
            ->assertJsonPath('data.department', null);
    }

    public function test_logout_revokes_current_token(): void
    {
        $user = User::factory()->create();
        $token = $user->createToken('mobile')->plainTextToken;

        $this->withToken($token)
            ->postJson('/api/v1/auth/logout')
            ->assertOk();

        $this->assertDatabaseCount('personal_access_tokens', 0);

        // Évite le cache du guard entre les deux requêtes du test.
        $this->app['auth']->forgetGuards();

        $this->withToken($token)
            ->getJson('/api/v1/auth/me')
            ->assertUnauthorized();
    }

    public function test_profile_updates_phone_only(): void
    {
        $user = User::factory()->create(['name' => 'Nom Initial']);
        Sanctum::actingAs($user);

        $this->putJson('/api/v1/auth/profile', [
            'phone' => '+2290100000000',
            'name' => 'Nom Modifié',
            'role' => 'director',
        ])->assertOk()
            ->assertJsonPath('data.phone', '+2290100000000')
            ->assertJsonPath('data.name', 'Nom Initial')
            ->assertJsonPath('data.role', 'employee');

        $this->assertSame('+2290100000000', $user->refresh()->phone);
    }

    public function test_change_password_revokes_other_tokens(): void
    {
        $user = User::factory()->create();
        $currentToken = $user->createToken('mobile')->plainTextToken;
        $user->createToken('autre-appareil');

        $this->withToken($currentToken)
            ->postJson('/api/v1/auth/change-password', [
                'current_password' => 'password',
                'new_password' => 'nouveau-mot-de-passe',
                'new_password_confirmation' => 'nouveau-mot-de-passe',
            ])->assertOk();

        $this->assertDatabaseCount('personal_access_tokens', 1);

        $this->postJson('/api/v1/auth/login', [
            'email' => $user->email,
            'password' => 'nouveau-mot-de-passe',
        ])->assertOk();
    }

    public function test_change_password_with_wrong_current_password_is_rejected(): void
    {
        Sanctum::actingAs(User::factory()->create());

        $this->postJson('/api/v1/auth/change-password', [
            'current_password' => 'incorrect',
            'new_password' => 'nouveau-mot-de-passe',
        ])->assertUnprocessable()->assertJsonValidationErrors('current_password');
    }
}
