<?php

namespace Tests\Feature\Audit;

use App\Enums\AttendanceStatus;
use App\Enums\UserRole;
use App\Models\AuditLog;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\Feature\Concerns\CreatesAttendances;
use Tests\TestCase;

class AttendanceCorrectionTest extends TestCase
{
    use CreatesAttendances;
    use RefreshDatabase;

    public function test_guest_is_rejected(): void
    {
        $attendance = $this->makeAttendance(User::factory()->create(), '2026-12-19', AttendanceStatus::Absent);

        $this->postJson("/api/v1/attendances/{$attendance->id}/correct", [
            'status' => 'present',
            'reason' => 'Erreur de saisie',
        ])->assertUnauthorized();
    }

    public function test_employee_role_is_forbidden(): void
    {
        $employee = User::factory()->create(['role' => UserRole::Employee]);
        $attendance = $this->makeAttendance($employee, '2026-12-19', AttendanceStatus::Absent);

        Sanctum::actingAs($employee);

        $this->postJson("/api/v1/attendances/{$attendance->id}/correct", [
            'status' => 'present',
            'reason' => 'Erreur de saisie',
        ])->assertForbidden();

        $this->assertSame(AttendanceStatus::Absent, $attendance->fresh()->status);
        $this->assertDatabaseCount('audit_logs', 0);
    }

    public function test_manager_corrects_the_status_and_the_change_is_audited(): void
    {
        $manager = User::factory()->create(['role' => UserRole::Manager]);
        $attendance = $this->makeAttendance(User::factory()->create(), '2026-12-19', AttendanceStatus::Absent);

        Sanctum::actingAs($manager);

        $this->postJson("/api/v1/attendances/{$attendance->id}/correct", [
            'status' => 'present',
            'reason' => 'Employé présent, badge non lu',
        ])
            ->assertOk()
            ->assertJsonPath('data.id', $attendance->id)
            ->assertJsonPath('data.status', 'present');

        $this->assertSame(AttendanceStatus::Present, $attendance->fresh()->status);

        $log = AuditLog::first();

        $this->assertSame('attendance.corrected', $log->action);
        $this->assertSame($manager->id, $log->user_id);
        $this->assertSame($attendance->id, (int) $log->subject_id);
        $this->assertSame(['status' => 'absent'], $log->old_values);
        $this->assertSame(['status' => 'present'], $log->new_values);
        $this->assertSame('Employé présent, badge non lu', $log->reason);
    }

    public function test_reason_is_required(): void
    {
        $manager = User::factory()->create(['role' => UserRole::Manager]);
        $attendance = $this->makeAttendance(User::factory()->create(), '2026-12-19', AttendanceStatus::Absent);

        Sanctum::actingAs($manager);

        $this->postJson("/api/v1/attendances/{$attendance->id}/correct", ['status' => 'present'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['reason']);

        $this->assertSame(AttendanceStatus::Absent, $attendance->fresh()->status);
        $this->assertDatabaseCount('audit_logs', 0);
    }

    public function test_unknown_status_is_rejected(): void
    {
        $manager = User::factory()->create(['role' => UserRole::Manager]);
        $attendance = $this->makeAttendance(User::factory()->create(), '2026-12-19', AttendanceStatus::Absent);

        Sanctum::actingAs($manager);

        $this->postJson("/api/v1/attendances/{$attendance->id}/correct", [
            'status' => 'inconnu',
            'reason' => 'Motif valable',
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['status']);
    }

    public function test_correcting_to_the_same_status_is_rejected(): void
    {
        $manager = User::factory()->create(['role' => UserRole::Director]);
        $attendance = $this->makeAttendance(User::factory()->create(), '2026-12-19', AttendanceStatus::Late);

        Sanctum::actingAs($manager);

        $this->postJson("/api/v1/attendances/{$attendance->id}/correct", [
            'status' => 'late',
            'reason' => 'Motif valable',
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['status']);

        $this->assertDatabaseCount('audit_logs', 0);
    }

    public function test_unknown_attendance_returns_404(): void
    {
        Sanctum::actingAs(User::factory()->create(['role' => UserRole::Manager]));

        $this->postJson('/api/v1/attendances/999999/correct', [
            'status' => 'present',
            'reason' => 'Motif valable',
        ])->assertNotFound();
    }
}
