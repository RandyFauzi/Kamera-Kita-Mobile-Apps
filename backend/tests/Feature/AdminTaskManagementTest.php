<?php

namespace Tests\Feature;

use App\Models\AdminUser;
use App\Models\SkilledTradeTask;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminTaskManagementTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_can_crud_tasks_and_sync_to_mobile_api(): void
    {
        $admin = AdminUser::create(['email' => 'admin@example.test', 'password' => 'admin-test-password', 'role' => 'administrator']);
        $reviewer = AdminUser::create(['email' => 'reviewer@example.test', 'password' => 'reviewer-test-password', 'role' => 'reviewer']);

        $this->actingAs($reviewer, 'admin')
            ->get(route('admin.tasks'))
            ->assertForbidden();

        // Landing view shows the 2 main domain choices before listing tasks
        $this->actingAs($admin, 'admin')
            ->get(route('admin.tasks'))
            ->assertOk()
            ->assertSee('Household')
            ->assertSee('Industrial')
            ->assertDontSee('Katalog Industrial');

        // Existing default tasks belong to Industrial
        $this->actingAs($admin, 'admin')
            ->get(route('admin.tasks', ['domain' => 'industrial']))
            ->assertOk()
            ->assertSee('Woodworking');

        $this->actingAs($admin, 'admin')
            ->get(route('admin.tasks', ['domain' => 'household']))
            ->assertOk()
            ->assertSee('Belum ada task di Household')
            ->assertDontSee('Perekaman pengerjaan kayu');

        $this->actingAs($admin, 'admin')
            ->post(route('admin.tasks.store'), [
                'domain' => 'household',
                'task_name' => 'Barista Espresso',
                'category' => 'Specialised professional',
                'description' => 'Ekstraksi espresso dan steaming susu dari sudut pandang orang pertama.',
                'estimated_minutes' => 8,
                'max_duration_minutes' => 15,
                'steps_text' => "Siapkan portafilter dan biji kopi\nTarik shot espresso dengan timer terlihat",
                'donts_text' => 'Jangan menutup cangkir dengan tangan',
                'active' => '1',
                'sort_order' => 10,
            ])
            ->assertRedirect(route('admin.tasks', ['domain' => 'household']));

        $created = SkilledTradeTask::where('task_name', 'Barista Espresso')->firstOrFail();
        $this->assertSame('household', $created->domain);

        $this->getJson('/api/mobile/skilled-trade/tasks?domain=household')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonFragment([
                'domain' => 'household',
                'task_name' => 'Barista Espresso',
                'category' => 'Specialised professional',
                'estimated_minutes' => 8,
                'max_duration_minutes' => 15,
            ]);

        $this->actingAs($admin, 'admin')
            ->patch(route('admin.tasks.toggle', $created))
            ->assertRedirect();

        $this->assertFalse($created->fresh()->active);

        $this->getJson('/api/mobile/skilled-trade/tasks')
            ->assertOk()
            ->assertJsonMissing(['task_name' => 'Barista Espresso']);

        $this->actingAs($admin, 'admin')
            ->put(route('admin.tasks.update', $created), [
                'domain' => 'household',
                'task_name' => 'Barista Manual Brew',
                'category' => 'Specialised professional',
                'description' => 'Updated description',
                'estimated_minutes' => 10,
                'max_duration_minutes' => 20,
                'steps_text' => "Siapkan V60 dan air panas\nTuang air secara bertahap",
                'donts_text' => 'Jangan keluar bingkai',
                'active' => '1',
                'sort_order' => 10,
            ])
            ->assertRedirect(route('admin.tasks', ['domain' => 'household']));

        $this->getJson('/api/mobile/skilled-trade/tasks')
            ->assertOk()
            ->assertJsonFragment(['task_name' => 'Barista Manual Brew']);

        $this->actingAs($admin, 'admin')
            ->delete(route('admin.tasks.destroy', $created))
            ->assertRedirect(route('admin.tasks', ['domain' => 'household']));

        $this->assertDatabaseMissing('skilled_trade_tasks', ['id' => $created->id]);
    }
}
