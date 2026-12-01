<?php

namespace Tests\Feature;

use App\Livewire\Identity\Login;
use App\Livewire\Identity\Register;
use App\Models\BusinessType;
use App\Models\User;
use Livewire\Features\SupportLockedProperties\CannotUpdateLockedPropertyException;
use Livewire\Livewire;
use Tests\TestCase;

/** Log-in / sign-up redesign: 3-step registration and the pop-up on public site pages. */
class AuthModalTest extends TestCase
{
    public function test_registration_walks_three_steps_and_validates_each_one(): void
    {
        Livewire::test(Register::class)
            ->assertSet('step', 1)
            ->call('next')->assertHasErrors(['business_name'])->assertSet('step', 1)
            ->set('business_name', 'Sokha Café')->call('next')->assertHasNoErrors()->assertSet('step', 2)
            ->call('next')->assertHasErrors(['name'])->assertSet('step', 2)
            ->set('name', 'Sokha')->call('next')->assertHasNoErrors()->assertSet('step', 3)
            ->call('back')->assertSet('step', 2)
            ->call('next')->assertSet('step', 3)
            ->set('email', 'owner@sokha.test')->set('password', 'secret-pass-123')
            ->call('register')->assertRedirect(route('app.dashboard'));

        $this->assertAuthenticatedAs(User::where('email', 'owner@sokha.test')->firstOrFail());
    }

    /** Email is only checked on the account step, so a taken email does not block step 1. */
    public function test_each_step_only_checks_its_own_fields(): void
    {
        User::factory()->create(['email' => 'taken@example.com']);
        Livewire::test(Register::class)
            ->set('email', 'taken@example.com')
            ->set('business_name', 'Shop')->call('next')->assertHasNoErrors()->assertSet('step', 2);
    }

    public function test_a_failed_submit_returns_to_the_first_step_with_an_error(): void
    {
        Livewire::test(Register::class)
            ->set('business_name', 'Shop')->call('next')
            ->set('name', 'Dara')->call('next')->assertSet('step', 3)
            ->set('business_name', '')
            ->set('email', 'dara@shop.test')->set('password', 'secret-pass-123')
            ->call('register')->assertHasErrors(['business_name'])->assertSet('step', 1);

        $this->assertGuest();
    }

    public function test_steps_cannot_be_skipped_from_the_browser(): void
    {
        Livewire::test(Register::class)->call('goTo', 3)->assertSet('step', 1);

        $this->expectException(CannotUpdateLockedPropertyException::class);
        Livewire::test(Register::class)->set('step', 3);
    }

    public function test_going_back_through_the_roadmap(): void
    {
        Livewire::test(Register::class)
            ->set('business_name', 'Shop')->call('next')
            ->set('name', 'Dara')->call('next')->assertSet('step', 3)
            ->call('goTo', 1)->assertSet('step', 1)->assertSet('dir', 'back')
            ->call('next')->assertSet('step', 2)->assertSet('dir', 'fwd');
    }

    /** Links such as /register?type=salon&plan=starter open the pop-up and preset the form. */
    public function test_pop_up_links_prefill_the_type_and_plan(): void
    {
        $salon = BusinessType::where('key', 'salon')->value('id');
        Livewire::test(Register::class)
            ->set('business_name', 'Shop')->call('next')->assertSet('step', 2)
            ->dispatch('auth-prefill', type: 'salon', plan: 'starter')
            ->assertSet('business_type_id', $salon)->assertSet('planSlug', 'starter')->assertSet('step', 1)
            // A plain "Start free" link clears the plan but keeps the chosen type.
            ->dispatch('auth-prefill', type: null, plan: null)
            ->assertSet('business_type_id', $salon)->assertSet('planSlug', null)
            // Unknown types are ignored.
            ->dispatch('auth-prefill', type: 'nope', plan: null)
            ->assertSet('business_type_id', $salon);
    }

    public function test_registering_while_signed_in_goes_to_the_dashboard(): void
    {
        [, $owner] = $this->makeBusiness();
        $this->actingAs($owner);
        Livewire::test(Register::class)
            ->set('business_name', 'Second')->set('business_type_id', BusinessType::query()->value('id'))
            ->set('name', 'X')->set('email', 'second@shop.test')->set('password', 'secret-pass-123')
            ->call('register')->assertRedirect(route('app.dashboard'));

        $this->assertDatabaseMissing('users', ['email' => 'second@shop.test']);
    }

    public function test_site_pages_include_the_pop_up_for_guests_only(): void
    {
        $this->get(route('home'))->assertOk()
            ->assertSee('data-auth-modal', false)
            ->assertSee('id="login-email"', false)
            ->assertSee('id="reg-business"', false);

        [, $owner] = $this->makeBusiness();
        $this->actingAs($owner)->get(route('home'))->assertOk()->assertDontSee('data-auth-modal', false);
    }

    /** The full pages keep working for direct links and auth redirects, without a second pop-up. */
    public function test_full_pages_render_the_same_design(): void
    {
        $this->get(route('login'))->assertOk()
            ->assertSee('auth-card', false)->assertSee('id="login-email"', false)
            ->assertSee('videos/story-login.webm', false)
            ->assertDontSee('data-auth-modal', false);
        $this->get(route('register'))->assertOk()
            ->assertSee('auth-card', false)->assertSee('id="reg-business"', false)
            ->assertSee('videos/story-order.webm', false)->assertSee('videos/story-team.webm', false)->assertSee('videos/story-ready.mp4', false)
            ->assertDontSee('data-auth-modal', false);
    }

    /** Step 1 shows the clip for the chosen business type; every type has one, then steps 2 and 3 follow. */
    public function test_the_video_follows_the_business_type_and_the_step(): void
    {
        $keys = BusinessType::query()->orderBy('sort')->pluck('key');
        $page = $this->get(route('register'))->assertOk();
        foreach (['story-order', 'story-beverage', 'story-grocery', 'story-retail', 'story-clothing', 'story-electronics', 'story-salon', 'story-services', 'story-dashboard'] as $clip) {
            $page->assertSee("videos/{$clip}.webm", false);
            $this->assertFileExists(public_path("videos/{$clip}.mp4"));
            $this->assertFileExists(public_path("videos/{$clip}-start.jpg"));
        }

        $component = Livewire::test(Register::class)->assertViewHas('activeSlide', 0);
        $component->set('business_type_id', BusinessType::where('key', 'salon')->value('id'))
            ->assertViewHas('activeSlide', $keys->search('salon'))
            ->set('business_name', 'Shop')->call('next')->assertViewHas('activeSlide', $keys->count())
            ->set('name', 'Dara')->call('next')->assertViewHas('activeSlide', $keys->count() + 1)
            ->call('goTo', 1)->assertViewHas('activeSlide', $keys->search('salon'));
    }

    public function test_login_still_works_inside_the_pop_up(): void
    {
        $u = User::factory()->create(['email' => 'pop@b.test', 'password' => 'right-password-1']);
        Livewire::test(Login::class, ['modal' => true])
            ->set('email', 'pop@b.test')->set('password', 'right-password-1')->call('login')->assertRedirect();
        $this->assertAuthenticatedAs($u);
    }
}
