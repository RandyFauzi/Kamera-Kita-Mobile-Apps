<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class MobileProfileTest extends TestCase
{
    use RefreshDatabase;

    public function test_profile_changes_persist_across_login_sessions(): void
    {
        $credentials = ['email' => 'contributor@example.test', 'password' => 'test-password'];
        $account = User::factory()->create([...$credentials, 'name' => 'Nama Lama']);
        $other = User::factory()->create(['name' => 'Kontributor Lain']);

        $this->patchJson('/api/mobile/me', ['name' => 'Nama Baru'])->assertUnauthorized();

        $token = $this->postJson('/api/mobile/login', $credentials)->assertOk()->json('token');
        $this->withToken($token)->getJson('/api/mobile/me')
            ->assertOk()
            ->assertJsonPath('user.height_cm', null);

        $this->patchJson('/api/mobile/me', [
            'name' => '  Nama Baru  ',
            'id' => $other->id,
            'email' => 'changed@example.test',
            'active' => false,
        ])->assertOk()
            ->assertJsonPath('user.id', $account->id)
            ->assertJsonPath('user.name', 'Nama Baru')
            ->assertJsonPath('user.email', $credentials['email'])
            ->assertJsonPath('user.height_cm', null);
        $this->patchJson('/api/mobile/me', ['height_cm' => 172])
            ->assertOk()
            ->assertJsonPath('user.name', 'Nama Baru')
            ->assertJsonPath('user.height_cm', 172);

        $this->assertDatabaseHas('users', [
            'id' => $account->id,
            'name' => 'Nama Baru',
            'email' => $credentials['email'],
            'height_cm' => 172,
            'active' => true,
        ]);
        $this->assertDatabaseHas('users', ['id' => $other->id, 'name' => 'Kontributor Lain', 'height_cm' => null]);

        $this->app['auth']->forgetGuards();
        $this->postJson('/api/mobile/logout')->assertNoContent();
        $this->app['auth']->forgetGuards();
        $this->patchJson('/api/mobile/me', ['name' => 'Token lama'])->assertUnauthorized();
        $nextToken = $this->postJson('/api/mobile/login', $credentials)->assertOk()->json('token');
        $this->assertNotSame($token, $nextToken);

        $this->withToken($nextToken)->getJson('/api/mobile/me')
            ->assertOk()
            ->assertJsonPath('user.name', 'Nama Baru')
            ->assertJsonPath('user.height_cm', 172);
        $this->patchJson('/api/mobile/me', ['height_cm' => null])
            ->assertOk()
            ->assertJsonPath('user.height_cm', null);
        $this->assertNull($account->fresh()->height_cm);
    }

    public function test_invalid_profile_changes_do_not_overwrite_saved_values(): void
    {
        $account = User::factory()->create(['name' => 'Nama Awal']);
        $account->height_cm = 165;
        $account->save();

        $this->withToken($account->createToken('test')->plainTextToken)
            ->patchJson('/api/mobile/me', ['name' => '  ', 'height_cm' => 999])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['name', 'height_cm']);
        $this->patchJson('/api/mobile/me', ['height_cm' => 170.5])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('height_cm');
        $this->patchJson('/api/mobile/me', ['email' => 'changed@example.test'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('profile');

        $this->assertDatabaseHas('users', ['id' => $account->id, 'name' => 'Nama Awal', 'height_cm' => 165]);
    }
}
