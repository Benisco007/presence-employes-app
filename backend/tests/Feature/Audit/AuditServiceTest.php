<?php

namespace Tests\Feature\Audit;

use App\Models\AuditLog;
use App\Models\User;
use App\Services\AuditService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AuditServiceTest extends TestCase
{
    use RefreshDatabase;

    public function test_it_records_who_what_old_new_and_reason(): void
    {
        $actor = User::factory()->create();
        $subject = User::factory()->create();

        $log = app(AuditService::class)->record(
            actor: $actor,
            action: 'attendance.corrected',
            subject: $subject,
            oldValues: ['status' => 'absent'],
            newValues: ['status' => 'present'],
            reason: 'Erreur de saisie constatée',
        );

        $this->assertDatabaseHas('audit_logs', [
            'id' => $log->id,
            'user_id' => $actor->id,
            'action' => 'attendance.corrected',
            'subject_id' => $subject->id,
            'reason' => 'Erreur de saisie constatée',
        ]);

        $fresh = AuditLog::find($log->id);
        $this->assertSame(['status' => 'absent'], $fresh->old_values);
        $this->assertSame(['status' => 'present'], $fresh->new_values);
        $this->assertNotNull($fresh->created_at);
    }

    public function test_it_keeps_the_log_when_the_actor_is_deleted(): void
    {
        $actor = User::factory()->create();
        $subject = User::factory()->create();

        $log = app(AuditService::class)->record($actor, 'attendance.corrected', $subject);

        $actor->delete();

        $this->assertNull($log->fresh()->user_id);
    }
}