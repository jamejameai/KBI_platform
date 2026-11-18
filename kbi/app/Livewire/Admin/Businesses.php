<?php

namespace App\Livewire\Admin;

use App\Livewire\Admin\Concerns\AdminComponent;
use App\Models\Business;
use App\Models\BusinessType;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;
use Livewire\WithPagination;

#[Layout('components.layouts.admin')]
#[Title('Businesses')]
class Businesses extends Component
{
    use AdminComponent, WithPagination;

    #[Url(except: '')]
    public string $search = '';

    #[Url(except: '')]
    public string $status = '';

    #[Url(except: '')]
    public string $type = '';

    public function updating(): void
    {
        $this->resetPage();
    }

    public function render()
    {
        $s = trim($this->search);
        $like = '%'.str_replace(['%', '_'], ['\%', '\_'], $s).'%';

        return view('livewire.admin.businesses', [
            'businesses' => Business::query()->with(['type', 'owner', 'subscription.plan'])->withCount(['memberships' => fn ($q) => $q->where('status', 'active')])
                ->when($s !== '', fn ($q) => $q->where(fn ($q) => $q->where('name', 'like', $like)->orWhere('slug', 'like', $like)->orWhere('phone', 'like', $like)
                    ->orWhereHas('owner', fn ($q) => $q->where('email', 'like', $like))))
                ->when(in_array($this->status, ['active', 'suspended'], true), fn ($q) => $q->where('status', $this->status))
                ->when($this->type !== '', fn ($q) => $q->where('business_type_id', (int) $this->type))
                ->latest()->paginate(30),
            'types' => BusinessType::orderBy('sort')->get(),
        ]);
    }
}
