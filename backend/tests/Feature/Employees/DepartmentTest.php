<?php

namespace Tests\Feature\Employees;

use App\Models\Department;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class DepartmentTest extends TestCase
{
    use RefreshDatabase;

    public function test_guest_cannot_access_departments(): void
    {
        $this->getJson('/api/v1/departments')->assertUnauthorized();
        $this->postJson('/api/v1/departments', ['name' => 'Comptabilité'])->assertUnauthorized();
    }

    public function test_connected_user_can_list_departments_in_name_order(): void
    {
        Sanctum::actingAs(User::factory()->create());

        Department::create(['name' => 'Ressources humaines']);
        Department::create(['name' => 'Comptabilité']);

        $this->getJson('/api/v1/departments')
            ->assertOk()
            ->assertJsonPath('data.0.name', 'Comptabilité')
            ->assertJsonPath('data.1.name', 'Ressources humaines');
    }

    public function test_director_can_create_and_update_department(): void
    {
        Sanctum::actingAs(User::factory()->director()->create());

        $this->postJson('/api/v1/departments', ['name' => 'Comptabilité'])
            ->assertCreated()
            ->assertJsonPath('data.name', 'Comptabilité');

        $department = Department::query()->firstOrFail();

        $this->putJson("/api/v1/departments/{$department->id}", ['name' => 'Finance'])
            ->assertOk()
            ->assertJsonPath('data.id', $department->id)
            ->assertJsonPath('data.name', 'Finance');
    }

    public function test_non_director_cannot_create_or_update_department(): void
    {
        Sanctum::actingAs(User::factory()->manager()->create());
        $department = Department::create(['name' => 'Comptabilité']);

        $this->postJson('/api/v1/departments', ['name' => 'Finance'])
            ->assertForbidden();

        $this->putJson("/api/v1/departments/{$department->id}", ['name' => 'Finance'])
            ->assertForbidden();

        $this->assertDatabaseHas('departments', [
            'id' => $department->id,
            'name' => 'Comptabilité',
        ]);
    }

    public function test_department_name_is_required_and_limited_to_255_characters(): void
    {
        Sanctum::actingAs(User::factory()->director()->create());

        $this->postJson('/api/v1/departments', ['name' => ''])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('name');

        $this->postJson('/api/v1/departments', ['name' => str_repeat('a', 256)])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('name');
    }
}
