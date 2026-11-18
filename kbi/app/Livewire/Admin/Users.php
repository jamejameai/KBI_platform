<?php

namespace App\Livewire\Admin;

use App\Livewire\Admin\Concerns\AdminComponent;
use App\Models\AuditLog;
use App\Models\User;
use App\Services\AuditLogger;
use Illuminate\Support\Facades\DB;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;
use Livewire\WithPagination;

#[Layout('components.layouts.admin')]
#[Title('Users')]
class Users extends Component
{
    use AdminComponent, WithPagination;

    #[Url(except: '')]
    public string $search = '';

    #[Url(except: '')]
    public string $kind = '';

    public $historyFor = null;

    public function updating(): void
    {
        $this->resetPage();
    }

    public function toggleStatus(int $id, AuditLogger $audit): void
    {
        $u = User::findOrFail($id);
        abort_if($u->id === auth()->id(), 422, 'You cannot suspend yourself.');
        if ($u->is_platform_admin) {
            $this->requireSuper();
        }
        $u->forceFill(['status' => $u->status === 'active' ? 'suspended' : 'active'])->save();
        if ($u->status === 'suspended') {
            DB::table('sessions')->where('user_id', $u->id)->delete();
        }
        $audit->platform('user.'.$u->status, $u);
        $this->toast('User '.$u->status.'.');
    }

    public function setAdmin(int $id, string $role, AuditLogger $audit): void
    {
        $this->requireSuper();
        abort_unless(in_array($role, ['none', 'support', 'super_admin'], true), 422);
        $u = User::findOrFail($id);
        abort_if($u->id === auth()->id(), 422);
        $u->forceFill(['is_platform_admin' => $role !== 'none', 'platform_role' => $role === 'none' ? null : $role])->save();
        $audit->platform('user.platform_role_changed', $u, ['role' => $role]);
        $this->toast('Role updated.');
    }

    public function render()
    {
        $s = trim($this->search);
        $like = '%'.str_replace(['%', '_'], ['\%', '\_'], $s).'%';

        return view('livewire.admin.users', [
            'users' => User::query()->withCount(['memberships' => fn ($q) => $q->where('status', 'active')])
                ->when($s !== '', fn ($q) => $q->where(fn ($q) => $q->where('name', 'like', $like)->orWhere('email', 'like', $like)))
                ->when($this->kind === 'admins', fn ($q) => $q->where('is_platform_admin', true))
                ->when($this->kind === 'owners', fn ($q) => $q->whereHas('memberships', fn ($q) => $q->where('role', 'owner')))
                ->when($this->kind === 'staff', fn ($q) => $q->whereHas('memberships', fn ($q) => $q->where('role', '!=', 'owner')))
                ->latest()->paginate(40),
            'history' => $this->historyFor ? AuditLog::query()->where('user_id', (int) $this->historyFor)->where('scope', 'security')->latest('id')->limit(30)->get() : collect(),
        ]);
    }
}
