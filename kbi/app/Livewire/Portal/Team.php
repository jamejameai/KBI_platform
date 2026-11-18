<?php

namespace App\Livewire\Portal;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\AuditLog;
use App\Models\Invitation;
use App\Models\Membership;
use App\Services\AuditLogger;
use App\Services\InvitationService;
use App\Support\Permissions;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;

#[Layout('components.layouts.portal')]
#[Title('Team')]
class Team extends Component
{
    use InteractsWithBusiness;

    protected string $permission = 'employees.manage';

    #[Url]
    public string $tab = 'members';

    public bool $showInvite = false;

    public array $invite = ['email' => '', 'role' => 'cashier', 'branches' => []];

    public ?string $inviteLink = null;

    public $editId = null;

    public array $edit = ['role' => '', 'branches' => [], 'grant' => [], 'revoke' => []];

    public function sendInvite(InvitationService $svc): void
    {
        $this->authorizeTo('employees.manage');
        $this->validate(['invite.email' => ['required', 'email:rfc', 'max:190'], 'invite.role' => ['required', 'in:'.implode(',', config('kbi.assignable_roles'))],
            'invite.branches' => ['array'], 'invite.branches.*' => ['integer']]);
        [$inv, $token] = $svc->invite($this->business(), auth()->user(), $this->invite['email'], $this->invite['role'], $this->invite['branches']);
        // Shown once so the owner can also share it on Telegram; never stored in plain text.
        $this->inviteLink = route('invitation.show', $token);
        $this->invite = ['email' => '', 'role' => 'cashier', 'branches' => []];
        $this->toast(__('Invitation sent.'));
    }

    public function revokeInvite(int $id, AuditLogger $audit): void
    {
        $this->authorizeTo('employees.manage');
        $inv = $this->business()->invitations()->findOrFail($id);
        $inv->forceFill(['revoked_at' => now()])->save();
        $audit->business('employee.invite_revoked', $inv, ['email' => $inv->email]);
        $this->toast(__('Invitation revoked.'));
    }

    public function startEdit(int $id): void
    {
        $this->authorizeTo('employees.manage');
        $m = $this->business()->memberships()->with('branches')->findOrFail($id);
        abort_if($m->role === 'owner', 403);
        $this->editId = $m->id;
        $this->edit = ['role' => $m->role, 'branches' => $m->branches->pluck('id')->map(fn ($i) => (string) $i)->all(),
            'grant' => $m->permissions['grant'] ?? [], 'revoke' => $m->permissions['revoke'] ?? []];
    }

    public function saveMember(AuditLogger $audit): void
    {
        $this->authorizeTo('employees.manage');
        $all = config('kbi.permissions');
        $this->validate(['edit.role' => ['required', 'in:'.implode(',', config('kbi.assignable_roles'))], 'edit.branches.*' => ['integer'],
            'edit.grant.*' => ['in:'.implode(',', $all)], 'edit.revoke.*' => ['in:'.implode(',', $all)]]);
        $m = $this->business()->memberships()->findOrFail((int) $this->editId);
        abort_if($m->role === 'owner', 403);
        $branches = $this->business()->branches()->whereIn('id', $this->edit['branches'])->pluck('id')->all();
        $m->forceFill(['role' => $this->edit['role'], 'permissions' => ['grant' => array_values($this->edit['grant']), 'revoke' => array_values($this->edit['revoke'])]])->save();
        $m->branches()->sync($branches);
        $audit->business('employee.updated', $m, ['role' => $m->role, 'branches' => $branches, 'permissions' => $m->permissions]);
        $this->editId = null;
        $this->toast(__('Team member updated.'));
    }

    public function revoke(int $id, InvitationService $svc): void
    {
        $this->authorizeTo('employees.manage');
        $svc->revokeMember($this->business()->memberships()->findOrFail($id), auth()->user());
        $this->toast(__('Access removed.'));
    }

    public function render()
    {
        $b = $this->business();
        $editing = $this->editId ? Membership::query()->where('business_id', $b->id)->find((int) $this->editId) : null;

        return view('livewire.portal.team', [
            'members' => $b->memberships()->with(['user', 'branches'])->orderByRaw("CASE role WHEN 'owner' THEN 0 WHEN 'manager' THEN 1 ELSE 2 END")->get(),
            'invites' => Invitation::query()->where('business_id', $b->id)->whereNull('accepted_at')->whereNull('revoked_at')->where('expires_at', '>', now())->latest()->get(),
            'branches' => $b->branches()->where('is_active', true)->get(),
            'activity' => $this->tab === 'activity' ? AuditLog::query()->where('business_id', $b->id)->where('scope', 'business')->with('user')->latest('id')->limit(100)->get() : collect(),
            'roleDefaults' => $editing ? Permissions::for((clone $editing)->forceFill(['permissions' => null, 'role' => $this->edit['role']])) : [],
        ]);
    }
}
