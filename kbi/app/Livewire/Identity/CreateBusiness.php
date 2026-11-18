<?php

namespace App\Livewire\Identity;

use App\Models\BusinessType;
use App\Services\BusinessRegistrar;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Component;

#[Layout('components.layouts.auth')]
#[Title('New business')]
class CreateBusiness extends Component
{
    public string $name = '';

    public ?int $business_type_id = null;

    public string $base_currency = 'USD';

    public function mount(): void
    {
        $this->business_type_id = BusinessType::query()->orderBy('sort')->value('id');
    }

    public function create(BusinessRegistrar $registrar)
    {
        $data = $this->validate([
            'name' => ['required', 'string', 'max:120'],
            'business_type_id' => ['required', 'exists:business_types,id'],
            'base_currency' => ['required', 'in:USD,KHR'],
        ]);
        // At most 10 owned workspaces per account (abuse guard).
        abort_if(auth()->user()->memberships()->where('role', 'owner')->count() >= 10, 422);
        $b = $registrar->create(auth()->user(), $data + ['default_locale' => app()->getLocale()]);
        session()->put('business_id', $b->id);
        session()->flash('toast', __('Your workspace is ready.'));

        return $this->redirectRoute('app.dashboard');
    }

    public function render()
    {
        return view('livewire.identity.create-business', ['types' => BusinessType::query()->orderBy('sort')->get()]);
    }
}
