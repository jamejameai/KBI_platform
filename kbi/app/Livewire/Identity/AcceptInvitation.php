<?php

namespace App\Livewire\Identity;

use App\Models\Invitation;
use App\Models\User;
use App\Services\InvitationService;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rules\Password;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Locked;
use Livewire\Attributes\Title;
use Livewire\Component;

#[Layout('components.layouts.auth')]
#[Title('Join a team')]
class AcceptInvitation extends Component
{
    #[Locked]
    public string $token = '';

    public string $name = '';

    public string $password = '';

    public function mount(string $token): void
    {
        $this->token = $token;
    }

    private function invitation(): ?Invitation
    {
        return app(InvitationService::class)->findPending($this->token);
    }

    public function accept(InvitationService $svc)
    {
        $inv = $this->invitation();
        abort_unless($inv, 404);

        if (Auth::check()) {
            $svc->accept($inv, Auth::user());
        } else {
            if (User::query()->where('email', $inv->email)->exists()) {
                session(['url.intended' => route('invitation.show', $this->token)]);

                return $this->redirectRoute('login');
            }
            $this->validate(['name' => ['required', 'string', 'max:120'], 'password' => ['required', Password::defaults()]]);
            $user = DB::transaction(function () use ($inv, $svc) {
                $user = User::create(['name' => $this->name, 'email' => $inv->email, 'password' => $this->password, 'locale' => app()->getLocale()]);
                $user->forceFill(['email_verified_at' => now()])->save(); // the emailed token proves the address
                $svc->accept($inv, $user);

                return $user;
            });
            Auth::login($user);
            session()->regenerate();
        }
        session()->put('business_id', $inv->business_id);
        session()->flash('toast', __('Welcome to the team!'));

        return $this->redirectRoute('app.dashboard');
    }

    public function render()
    {
        $inv = $this->invitation();

        return view('livewire.identity.accept-invitation', [
            'inv' => $inv?->load('business'),
            'exists' => $inv ? User::query()->where('email', $inv->email)->exists() : false,
            'wrongUser' => $inv && Auth::check() && strtolower(Auth::user()->email) !== $inv->email,
        ]);
    }
}
