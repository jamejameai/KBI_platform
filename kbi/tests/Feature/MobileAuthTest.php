<?php

namespace Tests\Feature;

use App\Models\Business;
use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

/** Sign-up and log-in from the KBI phone app: one account, shared with the web. */
class MobileAuthTest extends TestCase
{
    private function payload(array $overrides = []): array
    {
        return array_merge([
            'business_name' => 'Dara Salon',
            'business_type' => 'salon',
            'name' => 'Dara',
            'phone' => '012 345 678',
            'email' => 'Dara@Example.com',
            'password' => 'secret-pass-123',
            'locale' => 'km',
            'device_name' => 'Dara iPhone',
        ], $overrides);
    }

    public function test_register_creates_the_same_workspace_as_the_web_and_signs_the_phone_in(): void
    {
        Storage::fake('public');

        $res = $this->post(route('mobile.api.register'), $this->payload([
            'logo' => UploadedFile::fake()->image('logo.jpg', 600, 600),
        ]), ['Accept' => 'application/json'])
            ->assertCreated()
            ->assertJsonPath('ok', true)
            ->assertJsonPath('user.email', 'dara@example.com')
            ->assertJsonPath('businesses.0.name', 'Dara Salon')
            ->assertJsonPath('businesses.0.type', 'salon');

        $user = User::where('email', 'dara@example.com')->firstOrFail();
        $business = Business::where('owner_user_id', $user->id)->firstOrFail();
        $this->assertSame('km', $user->locale);
        $this->assertSame('km', $business->default_locale);
        $this->assertSame('owner', $user->activeMemberships()->firstOrFail()->role);
        $this->assertSame(1, $business->branches()->where('is_main', true)->count());
        Storage::disk('public')->assertExists($business->logo_path);
        $this->assertSame($business->logoUrl(), $res->json('businesses.0.logo_url'));

        $this->getJson(route('mobile.api.orders.index'), ['Authorization' => 'Bearer '.$res->json('token')])
            ->assertOk()->assertJsonPath('business.name', 'Dara Salon');

        $this->postJson(route('mobile.api.login'), ['email' => 'dara@example.com', 'password' => 'secret-pass-123'])
            ->assertOk()->assertJsonPath('businesses.0.type', 'salon');
    }

    public function test_register_works_without_logo_or_phone(): void
    {
        $this->postJson(route('mobile.api.register'), $this->payload(['phone' => '']))
            ->assertCreated()->assertJsonPath('businesses.0.logo_url', null);
    }

    public function test_register_reports_a_taken_email_with_a_code(): void
    {
        User::factory()->create(['email' => 'dara@example.com']);

        $this->postJson(route('mobile.api.register'), $this->payload())
            ->assertUnprocessable()->assertJsonPath('code', 'email_taken');
        $this->assertSame(0, Business::count());
    }

    public function test_register_rejects_bad_input_and_creates_nothing(): void
    {
        $this->postJson(route('mobile.api.register'), $this->payload([
            'business_name' => '', 'business_type' => 'spaceship', 'email' => 'nope', 'password' => 'short',
        ]))->assertUnprocessable()->assertJsonValidationErrors(['business_name', 'business_type', 'email', 'password']);

        $this->post(route('mobile.api.register'), $this->payload([
            'logo' => UploadedFile::fake()->create('logo.pdf', 10, 'application/pdf'),
        ]), ['Accept' => 'application/json'])->assertUnprocessable()->assertJsonValidationErrors(['logo']);

        $this->assertSame(0, User::count());
    }

    public function test_register_is_limited_per_network(): void
    {
        for ($i = 0; $i < 5; $i++) {
            $this->postJson(route('mobile.api.register'), $this->payload(['email' => "dara{$i}@example.com"]))->assertCreated();
        }
        $this->postJson(route('mobile.api.register'), $this->payload(['email' => 'dara9@example.com']))->assertTooManyRequests();
    }
}
