<?php

namespace Tests\Feature;

use App\Models\AdminUser;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class AdminAccountManagementTest extends TestCase
{
    use RefreshDatabase;

    public function test_administrator_can_crud_admin_accounts_separately_from_contributors(): void
    {
        $admin = AdminUser::create([
            'email' => 'owner@kamerakita.test',
            'password' => 'owner-password-1234',
            'role' => 'administrator',
        ]);
        $reviewer = AdminUser::create([
            'email' => 'reviewer@kamerakita.test',
            'password' => 'reviewer-password-1234',
            'role' => 'reviewer',
        ]);

        // Non-administrator cannot access Akun Admin
        $this->actingAs($reviewer, 'admin')
            ->get(route('admin.admins'))
            ->assertForbidden();

        // Administrator can view Akun Admin page
        $this->actingAs($admin, 'admin')
            ->get(route('admin.admins'))
            ->assertOk()
            ->assertSee('Akun Admin')
            ->assertSee('owner@kamerakita.test')
            ->assertSee('reviewer@kamerakita.test');

        // Create a new observer admin account
        $this->actingAs($admin, 'admin')
            ->post(route('admin.admins.store'), [
                'email' => 'Observer.Baru@KameraKita.test',
                'role' => 'observer',
                'password' => 'observer-pass-1234',
                'password_confirmation' => 'observer-pass-1234',
            ])
            ->assertRedirect(route('admin.admins'));

        $created = AdminUser::where('email', 'observer.baru@kamerakita.test')->first();
        $this->assertNotNull($created);
        $this->assertSame('observer', $created->role);

        // Update the created admin account (email, role, and password)
        $this->actingAs($admin, 'admin')
            ->put(route('admin.admins.update', $created), [
                'email' => 'qc.lead@kamerakita.test',
                'role' => 'reviewer',
                'password' => 'updated-secret-9999',
                'password_confirmation' => 'updated-secret-9999',
            ])
            ->assertRedirect(route('admin.admins'));

        $created->refresh();
        $this->assertSame('qc.lead@kamerakita.test', $created->email);
        $this->assertSame('reviewer', $created->role);
        $this->assertTrue(Hash::check('updated-secret-9999', $created->password));

        // Administrator cannot demote or delete themselves
        $this->actingAs($admin, 'admin')
            ->put(route('admin.admins.update', $admin), [
                'email' => $admin->email,
                'role' => 'reviewer',
            ])
            ->assertSessionHasErrors('role');

        $this->actingAs($admin, 'admin')
            ->delete(route('admin.admins.destroy', $admin))
            ->assertSessionHasErrors('admin');

        // Administrator can delete another admin account
        $this->actingAs($admin, 'admin')
            ->delete(route('admin.admins.destroy', $created))
            ->assertRedirect(route('admin.admins'));

        $this->assertDatabaseMissing('admin_users', ['id' => $created->id]);
        $this->assertDatabaseHas('audit_events', ['action' => 'admin.created']);
        $this->assertDatabaseHas('audit_events', ['action' => 'admin.updated']);
        $this->assertDatabaseHas('audit_events', ['action' => 'admin.deleted']);
    }
}
