<?php

namespace App\Livewire\Portal;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\DiningTable;
use App\Services\AuditLogger;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Component;

#[Layout('components.layouts.portal')]
#[Title('Tables')]
class Tables extends Component
{
    use InteractsWithBusiness;

    protected string $permission = 'menu.manage';

    public $editId = null;

    public array $form = ['name' => '', 'seats' => '', 'branch_id' => ''];

    public function edit($id = null): void
    {
        $t = $id ? DiningTable::query()->findOrFail($id) : null;
        $this->editId = $t?->id ?? 'new';
        $this->form = ['name' => $t->name ?? '', 'seats' => (string) ($t->seats ?? ''), 'branch_id' => (string) ($t->branch_id ?? '')];
    }

    public function save(): void
    {
        $data = $this->validate(['form.name' => ['required', 'string', 'max:40'], 'form.seats' => ['nullable', 'integer', 'min:1', 'max:100'],
            'form.branch_id' => ['nullable', 'integer']])['form'];
        $branchId = $data['branch_id'] ? $this->business()->branches()->whereKey($data['branch_id'])->value('id') : null;
        $payload = ['name' => $data['name'], 'seats' => $data['seats'] ?: null, 'branch_id' => $branchId];
        $this->editId === 'new' ? $this->business()->tables()->create($payload + ['is_active' => true]) : DiningTable::query()->findOrFail((int) $this->editId)->update($payload);
        $this->editId = null;
        $this->toast(__('Table saved.'));
    }

    public function toggle(int $id): void
    {
        $t = DiningTable::query()->findOrFail($id);
        $t->update(['is_active' => ! $t->is_active]);
    }

    /** Invalidates the printed QR code (e.g. if a code was copied or misused). */
    public function rotate(int $id, AuditLogger $audit): void
    {
        $t = DiningTable::query()->findOrFail($id);
        $t->forceFill(['qr_token' => DiningTable::newToken()])->save();
        $audit->business('table.qr_rotated', $t);
        $this->toast(__('New QR code created. Print and replace the old one.'));
    }

    public function delete(int $id): void
    {
        DiningTable::query()->findOrFail($id)->delete();
        $this->toast(__('Table removed.'));
    }

    public function render()
    {
        $b = $this->business();

        return view('livewire.portal.tables', [
            'tables' => DiningTable::query()->with('branch')->orderBy('name')->get(),
            'branches' => $b->branches()->where('is_active', true)->get(),
            'b' => $b,
        ]);
    }
}
