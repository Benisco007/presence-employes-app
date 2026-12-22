<?php

namespace Tests\Feature\Reports;

use App\Enums\AttendanceStatus;
use App\Enums\UserRole;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\Feature\Concerns\CreatesAttendances;
use Tests\TestCase;

class ReportTest extends TestCase
{
    use CreatesAttendances;
    use RefreshDatabase;

    private function seedAttendances(): void
    {
        $a = User::factory()->create(['name' => 'Alice', 'matricule' => 'EMP-001']);
        $b = User::factory()->create(['name' => 'Bruno', 'matricule' => 'EMP-002']);
        $c = User::factory()->create(['name' => 'Carine', 'matricule' => 'EMP-003']);

        $this->makeAttendance($a, '2026-12-10', AttendanceStatus::Present);
        $this->makeAttendance($b, '2026-12-11', AttendanceStatus::Late);
        $this->makeAttendance($c, '2026-12-12', AttendanceStatus::Late);
    }

    public function test_guest_is_rejected(): void
    {
        $this->getJson('/api/v1/reports')->assertUnauthorized();
    }

    public function test_employee_role_is_forbidden(): void
    {
        Sanctum::actingAs(User::factory()->create(['role' => UserRole::Employee]));

        $this->getJson('/api/v1/reports')->assertForbidden();
        $this->getJson('/api/v1/reports/export?format=csv')->assertForbidden();
    }

    public function test_manager_gets_the_report_newest_first(): void
    {
        $this->seedAttendances();
        Sanctum::actingAs(User::factory()->create(['role' => UserRole::Manager]));

        $this->getJson('/api/v1/reports')
            ->assertOk()
            ->assertJsonCount(3, 'data')
            ->assertJsonPath('data.0.attendance_date', '2026-12-12')
            ->assertJsonPath('data.0.employee.name', 'Carine')
            ->assertJsonPath('data.0.employee.matricule', 'EMP-003')
            ->assertJsonPath('data.0.status', 'late')
            ->assertJsonPath('meta.current_page', 1)
            ->assertJsonPath('meta.last_page', 1)
            ->assertJsonPath('meta.total', 3);
    }

    public function test_report_can_be_filtered_by_status_and_dates(): void
    {
        $this->seedAttendances();
        Sanctum::actingAs(User::factory()->create(['role' => UserRole::Director]));

        $this->getJson('/api/v1/reports?status=late')
            ->assertOk()
            ->assertJsonPath('meta.total', 2);

        $this->getJson('/api/v1/reports?from=2026-12-11&to=2026-12-11')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.employee.name', 'Bruno');
    }

    public function test_invalid_filters_are_rejected(): void
    {
        Sanctum::actingAs(User::factory()->create(['role' => UserRole::Manager]));

        $this->getJson('/api/v1/reports?status=inconnu')
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['status']);

        $this->getJson('/api/v1/reports?from=2026-12-10&to=2026-12-01')
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['to']);
    }

    public function test_csv_export_contains_the_rows(): void
    {
        $this->seedAttendances();
        Sanctum::actingAs(User::factory()->create(['role' => UserRole::Manager]));

        $response = $this->get('/api/v1/reports/export?format=csv&status=late');

        $response->assertOk();

        $content = $response->streamedContent();

        $this->assertStringContainsString('Matricule', $content);
        $this->assertStringContainsString('EMP-002', $content);
        $this->assertStringContainsString('EMP-003', $content);
        $this->assertStringNotContainsString('EMP-001', $content);
        $this->assertStringContainsString('En retard', $content);
    }

    public function test_pdf_export_is_not_available_yet(): void
    {
        Sanctum::actingAs(User::factory()->create(['role' => UserRole::Manager]));

        $this->getJson('/api/v1/reports/export?format=pdf')
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['format']);
    }

    public function test_export_requires_a_known_format(): void
    {
        Sanctum::actingAs(User::factory()->create(['role' => UserRole::Manager]));

        $this->getJson('/api/v1/reports/export')
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['format']);
    }
}
