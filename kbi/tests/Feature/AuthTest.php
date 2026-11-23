<?php

namespace Tests\Feature;

use App\Livewire\Identity\AcceptInvitation;
use App\Livewire\Identity\ForgotPassword;
use App\Livewire\Identity\Login;
use App\Livewire\Identity\Register;
use App\Livewire\Identity\ResetPassword;
use App\Models\BusinessType;
use App\Models\Membership;
use App\Models\Plan;
use App\Models\User;
use App\Notifications\InvitationNotification;
use App\Services\InvitationService;
use Illuminate\Auth\Notifications\ResetPassword as ResetPasswordNotification;
use Illuminate\Support\Facades\Notification;
use Illuminate\Validation\ValidationException;
use Livewire\Livewire;
use Tests\TestCase;

/** Scenario 1: registration → workspace → products → invite team. */
class AuthTest extends TestCase
{
    public function test_registration_creates_owner_workspace_branch_and_trial(): void
    {
        Livewire::withQueryParams(['plan' => 'starter'])->test(Register::class)
            ->set('name', 'Sokha')->set('email', 'Sokha@Example.com')->set('password', 'secret-pass-123')
            ->set('business_name', 'Sokha Café')->set('business_type_id', BusinessType::where('key', 'restaurant')->value('id'))
            ->call('register')->assertRedirect(route('app.dashboard'));

        $u = User::where('email', 'sokha@example.com')->firstOrFail();
        $this->assertAuthenticatedAs($u);
        $m = Membership::where('user_id', $u->id)->firstOrFail();
        $this->assertSame('owner', $m->role);
        $this->assertSame(1, $m->business->branches()->where('is_main', true)->count());
        $sub = $m->business->subscriptions()->first();
        $this->assertSame('trialing', $sub->status);
        $this->assertSame(Plan::where('slug', 'starter')->value('id'), $sub->plan_id);
        $this->get(route('app.dashboard'))->assertOk()->assertSee('Sokha Café');
    }

    /** "Start free with this setup" on the home Solutions panel links to /register?type=…; unknown keys fall back to the first type. */
    public function test_registration_preselects_the_business_type_from_the_link(): void
    {
        Livewire::withQueryParams(['type' => 'salon'])->test(Register::class)
            ->assertSet('business_type_id', BusinessType::where('key', 'salon')->value('id'));
        Livewire::withQueryParams(['type' => 'nope'])->test(Register::class)
            ->assertSet('business_type_id', BusinessType::orderBy('sort')->value('id'));
    }

    public function test_registration_validates_input(): void
    {
        User::factory()->create(['email' => 'taken@example.com']);
        Livewire::test(Register::class)->set('email', 'taken@example.com')->set('password', 'short')
            ->call('register')->assertHasErrors(['email', 'password', 'name', 'business_name']);
    }

    public function test_login_logout_and_throttling(): void
    {
        $u = User::factory()->create(['email' => 'a@b.test', 'password' => 'right-password-1']);
        Livewire::test(Login::class)->set('email', 'a@b.test')->set('password', 'wrong')->call('login')->assertHasErrors('email');
        Livewire::test(Login::class)->set('email', 'a@b.test')->set('password', 'right-password-1')->call('login')->assertRedirect();
        $this->assertAuthenticatedAs($u);
        $this->post(route('logout'))->assertRedirect(route('home'));
        $this->assertGuest();

        foreach (range(1, 5) as $_) {
            Livewire::test(Login::class)->set('email', 'a@b.test')->set('password', 'nope')->call('login');
        }
        Livewire::test(Login::class)->set('email', 'a@b.test')->set('password', 'right-password-1')->call('login')
            ->assertHasErrors('email');
        $this->assertGuest();
        $this->assertDatabaseHas('audit_logs', ['scope' => 'security', 'action' => 'auth.failed']);
    }

    public function test_suspended_users_cannot_log_in(): void
    {
        $u = User::factory()->create(['email' => 's@b.test', 'password' => 'right-password-1']);
        $u->forceFill(['status' => 'suspended'])->save();
        Livewire::test(Login::class)->set('email', 's@b.test')->set('password', 'right-password-1')->call('login')->assertHasErrors('email');
        $this->assertGuest();
    }

    public function test_password_reset_does_not_reveal_accounts_and_resets(): void
    {
        Notification::fake();
        $u = User::factory()->create(['email' => 'r@b.test']);
        Livewire::test(ForgotPassword::class)->set('email', 'nobody@b.test')->call('send')->assertSet('sent', true);
        Livewire::test(ForgotPassword::class)->set('email', 'r@b.test')->call('send')->assertSet('sent', true);
        $token = null;
        Notification::assertSentTo($u, ResetPasswordNotification::class, function ($n) use (&$token) {
            $token = $n->token;

            return true;
        });
        Livewire::test(ResetPassword::class, ['token' => $token])->set('email', 'r@b.test')
            ->set('password', 'brand-new-pass-1')->set('password_confirmation', 'brand-new-pass-1')
            ->call('resetPassword')->assertRedirect(route('login'));
        $this->assertTrue(\Hash::check('brand-new-pass-1', $u->fresh()->password));
    }

    public function test_invitation_flow_for_a_new_employee(): void
    {
        Notification::fake();
        [$b, $owner] = $this->makeBusiness();
        $branch = $b->branches()->first();
        [$inv, $token] = app(InvitationService::class)->invite($b, $owner, 'Cook@Shop.test', 'kitchen', [$branch->id]);
        Notification::assertSentOnDemand(InvitationNotification::class);
        $this->assertNotSame($token, $inv->token_hash, 'Only a hash of the token is stored');

        Livewire::test(AcceptInvitation::class, ['token' => $token])->set('name', 'Cook')->set('password', 'kitchen-pass-1')
            ->call('accept')->assertRedirect(route('app.dashboard'));
        $cook = User::where('email', 'cook@shop.test')->firstOrFail();
        $m = $cook->membershipFor($b);
        $this->assertSame('kitchen', $m->role);
        $this->assertSame([$branch->id], $m->branches()->pluck('branches.id')->all());

        // A used invitation cannot be reused.
        $this->assertNull(app(InvitationService::class)->findPending($token));
    }

    public function test_invitation_cannot_be_accepted_by_a_different_account(): void
    {
        Notification::fake();
        [$b, $owner] = $this->makeBusiness();
        [, $token] = app(InvitationService::class)->invite($b, $owner, 'right@shop.test', 'cashier');
        $other = User::factory()->create(['email' => 'wrong@shop.test']);
        Livewire::actingAs($other)->test(AcceptInvitation::class, ['token' => $token])->call('accept')->assertHasErrors('token');
        $this->assertNull($other->fresh()->membershipFor($b));
    }

    public function test_team_size_is_limited_by_plan(): void
    {
        Notification::fake();
        [$b, $owner] = $this->makeBusiness(plan: 'free'); // free plan: 2 team members
        app(InvitationService::class)->invite($b, $owner, 'one@shop.test', 'cashier');
        $this->expectException(ValidationException::class);
        app(InvitationService::class)->invite($b, $owner, 'two@shop.test', 'cashier');
    }

    public function test_owner_role_cannot_be_assigned_or_removed(): void
    {
        Notification::fake();
        [$b, $owner] = $this->makeBusiness();
        try {
            app(InvitationService::class)->invite($b, $owner, 'x@shop.test', 'owner');
            $this->fail('owner is not assignable');
        } catch (ValidationException) {
            $this->assertTrue(true);
        }
        $this->expectException(ValidationException::class);
        app(InvitationService::class)->revokeMember($owner->membershipFor($b), $owner);
    }

    public function test_language_switch_persists_for_the_user(): void
    {
        $u = User::factory()->create();
        $this->actingAs($u)->get(route('locale', 'km'))->assertRedirect();
        $this->assertSame('km', $u->fresh()->locale);
        $this->get(route('home'))->assertSee('lang="km"', false);
        $this->get(route('locale', 'fr'))->assertNotFound();
    }
}
