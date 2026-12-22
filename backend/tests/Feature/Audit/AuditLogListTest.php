<?php

namespace Tests\Feature\Audit;

use App\Enums\UserRole;
use App\Models\User;
use App\Services\AuditService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AuditLogListTest extends TestCase
{
    use RefreshDatabase;

    public function test_guest_is_rejected(): void
    {
        $this->getJson('/api/v1/audit-logs')->assertUnauthorized();
    }

    public function test_employee_role_is_forbidden(): void
    {
        Sanctum::actingAs(User::factory()->create(['role' => UserRole::Employee]));

        $this->getJson('/api/v1/audit-logs')
            ->assertForbidden()
            ->assertJsonPath('message', 'Accès réservé au Responsable / RH et au Directeur.');
    }

    public function test_manager_and_director_can_read_the_log_newest_first(): void
    {
        $manager = User::factory()->create(['role' => UserRole::Manager]);
        $director = User::factory()->create(['role' => UserRole::Director]);
        $subject = User::factory()->create();

        $audit = app(AuditService::class);
        $audit->record($director, 'attendance.corrected', $subject, ['status' => 'absent'], ['status' => 'present'], 'Premier motif');
        $audit->record($director, 'attendance.corrected', $subject, ['status' => 'late'], ['status' => 'present'], 'Second motif');

        foreach ([$manager, $director] as $reader) {
            Sanctum::actingAs($reader);

            $this->getJson('/api/v1/audit-logs')
                ->assertOk()
                ->assertJsonCount(2, 'data')
                ->assertJsonPath('data.0.reason', 'Second motif')
                ->assertJsonPath('data.1.reason', 'Premier motif')
                ->assertJsonPath('data.0.actor.id', $director->id)
                ->assertJsonPath('data.0.old_values.status', 'late')
                ->assertJsonPath('data.0.new_values.status', 'present')
                ->assertJsonPath('meta.total', 2);
        }
    }
}
