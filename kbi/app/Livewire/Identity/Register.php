<?php

namespace App\Livewire\Identity;

use App\Models\BusinessType;
use App\Models\Plan;
use App\Models\User;
use App\Services\BusinessRegistrar;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Str;
use Illuminate\Validation\Rules\Password;
use Illuminate\Validation\ValidationException;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Locked;
use Livewire\Attributes\On;
use Livewire\Attributes\Title;
use Livewire\Component;

/**
 * Sign-up in three steps — 1 Business, 2 You, 3 Account — each validated before moving on.
 * Used as the /register page and inside the pop-up on public site pages (`modal`).
 */
#[Layout('components.layouts.auth', ['wide' => true])]
#[Title('Create your business')]
class Register extends Component
{
    /** @var array<int, list<string>> Fields checked on each step. */
    private const STEP_FIELDS = [
        1 => ['business_name', 'business_type_id'],
        2 => ['name', 'phone'],
        3 => ['email', 'password'],
    ];

    public string $name = '';

    public string $email = '';

    public string $phone = '';

    public string $password = '';

    public string $business_name = '';

    public ?int $business_type_id = null;

    #[Locked]
    public int $step = 1;

    /** Direction of the last step change ('fwd' | 'back'), so the new step slides in from the right side. */
    #[Locked]
    public string $dir = 'fwd';

    #[Locked]
    public ?string $planSlug = null;

    #[Locked]
    public bool $modal = false;

    /** `?type=<key>` (from "Start free with this setup" on the home page) preselects that business type; `?plan=<slug>` picks the plan. */
    public function mount(bool $modal = false): void
    {
        $this->modal = $modal;
        $plan = request()->query('plan');
        $this->planSlug = is_string($plan) && $plan !== '' ? $plan : null;
        $type = request()->query('type');
        $this->business_type_id = $this->businessTypeId(is_string($type) ? $type : null)
            ?? BusinessType::query()->orderBy('sort')->value('id');
    }

    /** The pop-up passes the link's `?type=` and `?plan=` each time it opens the sign-up view. */
    #[On('auth-prefill')]
    public function prefill(?string $type = null, ?string $plan = null): void
    {
        if ($typeId = $this->businessTypeId($type)) {
            $this->business_type_id = $typeId;
            $this->goTo(1);
        }
        $this->planSlug = $plan ?: null;
    }

    /** The form's Enter / main button: next step, or create the business on the last step. */
    public function submit(BusinessRegistrar $registrar)
    {
        if ($this->step < count(self::STEP_FIELDS)) {
            $this->next();

            return null;
        }

        return $this->register($registrar);
    }

    public function next(): void
    {
        $this->validate(Arr::only($this->fieldRules(), self::STEP_FIELDS[$this->step]));
        $this->dir = 'fwd';
        $this->step = min($this->step + 1, count(self::STEP_FIELDS));
    }

    public function back(): void
    {
        $this->goTo($this->step - 1);
    }

    /** Only completed steps can be revisited; moving forward always goes through `next()`. */
    public function goTo(int $step): void
    {
        if ($step < 1 || $step >= $this->step) {
            return;
        }
        $this->resetErrorBag();
        $this->dir = 'back';
        $this->step = $step;
    }

    public function register(BusinessRegistrar $registrar)
    {
        if (Auth::check()) {
            return $this->redirectRoute('app.dashboard');
        }
        $key = 'register:'.request()->ip();
        if (RateLimiter::tooManyAttempts($key, 5)) {
            throw ValidationException::withMessages(['email' => __('Too many sign-ups from this network. Please try again later.')]);
        }
        try {
            $data = $this->validate($this->fieldRules());
        } catch (ValidationException $e) {
            $this->showFirstStepWithErrors(array_keys($e->errors()));
            throw $e;
        }
        RateLimiter::hit($key, 3600);

        $user = DB::transaction(function () use ($data, $registrar) {
            $user = User::create(['name' => $data['name'], 'email' => Str::lower($data['email']), 'phone' => $data['phone'] ?: null,
                'password' => $data['password'], 'locale' => app()->getLocale()]);
            $plan = $this->planSlug ? Plan::query()->where('slug', $this->planSlug)->where('is_active', true)->where('is_public', true)->first() : null;
            $registrar->create($user, ['name' => $data['business_name'], 'business_type_id' => $data['business_type_id'],
                'phone' => $data['phone'] ?: null, 'plan_id' => $plan?->id, 'default_locale' => app()->getLocale()]);

            return $user;
        });

        Auth::login($user);
        session()->regenerate();
        session()->flash('toast', __('Welcome to KBI! Your workspace is ready.'));

        return $this->redirectRoute('app.dashboard');
    }

    public function render()
    {
        $types = BusinessType::query()->orderBy('sort')->get();
        // Step 1 shows the clip for the chosen business type (one slide per type, in tile order); steps 2–3 follow.
        $slides = [
            ...$types->map(fn (BusinessType $type) => $this->typeSlide($type->key))->all(),
            ['video' => 'story-team', 'pos' => '50% 50%',
                'title' => __('Your team, each with the right access'), 'sub' => __('Invite cashiers and kitchen staff. Each sees only what they need.')],
            ['video' => 'story-ready', 'pos' => '50% 50%',
                'title' => __('Ready in seconds'), 'sub' => __('Your workspace opens as soon as you sign up.')],
        ];
        $typeIndex = $types->search(fn (BusinessType $type) => (int) $type->id === (int) $this->business_type_id);
        $activeSlide = $this->step === 1 ? ($typeIndex === false ? 0 : $typeIndex) : $types->count() + $this->step - 2;

        return view('livewire.identity.register', [
            'types' => $types,
            'slides' => $slides,
            'activeSlide' => $activeSlide,
            'stepLabels' => [__('Business'), __('You'), __('Account')],
        ]);
    }

    /**
     * The clip and caption that show a business type what KBI does for it.
     *
     * @return array{video: string, pos: string, title: string, sub: string}
     */
    private function typeSlide(string $key): array
    {
        return match ($key) {
            'restaurant' => ['video' => 'story-order', 'pos' => '50% 50%',
                'title' => __('Customers order from their phone'), 'sub' => __('Scan the QR, choose and send — no app to install.')],
            'beverage' => ['video' => 'story-beverage', 'pos' => '50% 50%',
                'title' => __('Every size, priced right'), 'sub' => __('Pick a size and it is added to the sale in one tap.')],
            'grocery' => ['video' => 'story-grocery', 'pos' => '50% 50%',
                'title' => __('Scan, sell, done'), 'sub' => __('Scan barcodes at the counter. Totals show in dollars and riel.')],
            'retail' => ['video' => 'story-retail', 'pos' => '50% 50%',
                'title' => __('Stock that counts itself'), 'sub' => __('Every sale updates your stock and flags what is running low.')],
            'clothing' => ['video' => 'story-clothing', 'pos' => '50% 50%',
                'title' => __('Every size and colour, tracked'), 'sub' => __('Sell by size and colour, with stock for each one.')],
            'electronics' => ['video' => 'story-electronics', 'pos' => '50% 50%',
                'title' => __('Sell now, collect later'), 'sub' => __('Record credit sales in the debt book and see who owes you.')],
            'salon' => ['video' => 'story-salon', 'pos' => '50% 50%',
                'title' => __('Your day, booked'), 'sub' => __('Book by service and staff, then mark each visit done.')],
            'services' => ['video' => 'story-services', 'pos' => '50% 50%',
                'title' => __('From booking to paid'), 'sub' => __('Mark the job done, then charge it at the point of sale.')],
            default => ['video' => 'story-dashboard', 'pos' => '4% 50%',
                'title' => __('Every sale, counted for you'), 'sub' => __('Sales, costs and profit update as you work.')],
        };
    }

    /** @return array<string, list<mixed>> */
    private function fieldRules(): array
    {
        return [
            'business_name' => ['required', 'string', 'max:120'],
            'business_type_id' => ['required', 'exists:business_types,id'],
            'name' => ['required', 'string', 'max:120'],
            'phone' => ['nullable', 'string', 'max:32'],
            'email' => ['required', 'string', 'email:rfc', 'max:190', 'unique:users,email'],
            'password' => ['required', Password::defaults()],
        ];
    }

    /** @param  list<string>  $failedFields */
    private function showFirstStepWithErrors(array $failedFields): void
    {
        foreach (self::STEP_FIELDS as $step => $fields) {
            if (array_intersect($fields, $failedFields)) {
                if ($step < $this->step) {
                    $this->dir = 'back';
                    $this->step = $step;
                }

                return;
            }
        }
    }

    private function businessTypeId(?string $key): ?int
    {
        return $key ? BusinessType::query()->where('key', $key)->value('id') : null;
    }
}
