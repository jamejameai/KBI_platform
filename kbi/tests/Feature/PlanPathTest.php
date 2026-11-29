<?php

namespace Tests\Feature;

use App\Models\Plan;
use App\Support\PlanPath;
use Tests\TestCase;

/** Home pricing as a growth path: each plan lists only what it adds to the one before. */
class PlanPathTest extends TestCase
{
    private function steps(): array
    {
        $plans = Plan::query()->where('is_active', true)->where('is_public', true)->orderBy('sort')->with('entitlements')->get();

        return collect(PlanPath::steps($plans))->keyBy(fn (array $s) => $s['plan']->slug)->all();
    }

    public function test_the_first_plan_lists_everything_it_includes(): void
    {
        $free = $this->steps()['free'];
        $this->assertNull($free['after']);
        $this->assertSame(['1 · Branches', '2 · Team members', '50 · Products', '20 · AI questions / month', 'Digital menu & QR ordering', 'Telegram Mini App'], $free['unlocks']);
    }

    public function test_later_plans_list_only_what_they_add(): void
    {
        $steps = $this->steps();
        $this->assertSame('Free', $steps['starter']['after']);
        $this->assertSame(['5 · Team members', '300 · Products', '200 · AI questions / month', 'Online storefront', 'Kitchen display'], $steps['starter']['unlocks']);
        $this->assertSame(['3 · Branches', '15 · Team members', 'Unlimited · Products', '1000 · AI questions / month'], $steps['professional']['unlocks']);
        $this->assertSame('Professional', $steps['business-plus']['after']);
        $this->assertContains('Unlimited · Team members', $steps['business-plus']['unlocks']);
        $this->assertNotContains('Unlimited · Products', $steps['business-plus']['unlocks']);
    }

    public function test_the_second_most_expensive_plan_is_featured(): void
    {
        $featured = collect($this->steps())->filter(fn (array $s) => $s['featured'])->keys()->all();
        $this->assertSame(['professional'], $featured);
    }

    public function test_home_pricing_is_a_growth_path_in_both_languages(): void
    {
        $this->get(route('home'))->assertOk()
            ->assertSee('x-data="kbiPlanPath"', false)
            ->assertSee('Start here')
            ->assertSee('Everything in Free, plus')
            ->assertSeeInOrder(['Free', 'Starter', 'Professional', 'Business Plus'])
            ->assertSee('href="'.route('register', ['plan' => 'starter']).'"', false)
            ->assertSee('data-price="12.00"', false);

        $this->withSession(['locale' => 'km'])->get(route('home'))->assertOk()
            ->assertSee('ចាប់ផ្តើមនៅទីនេះ');

        $this->get(route('pricing'))->assertOk()->assertDontSee('x-data="kbiPlanPath"', false);
    }
}
