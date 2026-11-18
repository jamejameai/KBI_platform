<?php

namespace App\Livewire\Portal;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Appointment;
use App\Models\Product;
use Illuminate\Support\Carbon;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;

/** Service-business extension: bookings with service, staff and duration. */
#[Layout('components.layouts.portal')]
#[Title('Appointments')]
class Appointments extends Component
{
    use InteractsWithBusiness;

    protected string $permission = 'appointments.manage';

    #[Url]
    public string $day = '';

    public bool $showForm = false;

    public array $form = [];

    public function mount(): void
    {
        $this->day = strtotime($this->day) ? $this->day : now()->toDateString();
        $this->resetForm();
    }

    private function resetForm(): void
    {
        $this->form = ['customer_name' => '', 'customer_phone' => '', 'product_id' => '', 'membership_id' => '', 'date' => $this->day, 'time' => '09:00', 'duration_minutes' => 60, 'note' => ''];
    }

    public function shift(int $days): void
    {
        $this->day = Carbon::parse($this->day)->addDays($days)->toDateString();
    }

    public function save(): void
    {
        $this->authorizeTo('appointments.manage');
        $d = $this->validate(['form.customer_name' => ['required', 'string', 'max:120'], 'form.customer_phone' => ['nullable', 'string', 'max:32'],
            'form.product_id' => ['nullable', 'integer'], 'form.membership_id' => ['nullable', 'integer'], 'form.date' => ['required', 'date'],
            'form.time' => ['required', 'date_format:H:i'], 'form.duration_minutes' => ['required', 'integer', 'min:5', 'max:600'], 'form.note' => ['nullable', 'string', 'max:250']])['form'];
        $b = $this->business();
        $a = new Appointment([
            'customer_name' => $d['customer_name'], 'customer_phone' => $d['customer_phone'] ?: null,
            'product_id' => $d['product_id'] ? Product::query()->where('type', 'service')->whereKey($d['product_id'])->value('id') : null,
            'membership_id' => $d['membership_id'] ? $b->memberships()->where('status', 'active')->whereKey($d['membership_id'])->value('id') : null,
            'starts_at' => Carbon::parse($d['date'].' '.$d['time']), 'duration_minutes' => $d['duration_minutes'], 'note' => $d['note'] ?: null,
            'branch_id' => $b->branches()->where('is_main', true)->value('id'), 'status' => 'booked',
        ]);
        $a->business_id = $b->id;
        $a->save();
        $this->showForm = false;
        $this->day = $d['date'];
        $this->resetForm();
        $this->toast(__('Appointment booked.'));
    }

    public function setStatus(int $id, string $status): void
    {
        $this->authorizeTo('appointments.manage');
        abort_unless(in_array($status, ['booked', 'completed', 'cancelled', 'no_show'], true), 422);
        Appointment::query()->findOrFail($id)->update(['status' => $status]);
    }

    public function render()
    {
        $b = $this->business();

        return view('livewire.portal.appointments', [
            'items' => Appointment::query()->with(['service', 'staff.user'])->whereDate('starts_at', $this->day)->orderBy('starts_at')->get(),
            'services' => Product::query()->where('type', 'service')->whereNull('archived_at')->orderBy('name_en')->get(),
            'staff' => $b->memberships()->where('status', 'active')->with('user')->get(),
        ]);
    }
}
