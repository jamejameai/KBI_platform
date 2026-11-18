<?php

namespace App\Services;

use App\Models\Business;
use App\Models\Invitation;
use App\Models\Membership;
use App\Models\User;
use App\Notifications\InvitationNotification;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class InvitationService
{
    public function __construct(private AuditLogger $audit, private EntitlementService $entitlements) {}

    /** @return array{0: Invitation, 1: string} invitation and the plain token (shown once / emailed) */
    public function invite(Business $business, User $by, string $email, string $role, array $branchIds = []): array
    {
        if (! in_array($role, config('kbi.assignable_roles'), true)) {
            throw ValidationException::withMessages(['role' => __('Invalid role.')]);
        }
        $email = Str::lower(trim($email));
        $members = $business->memberships()->where('status', 'active')->count();
        $pending = $business->invitations()->whereNull('accepted_at')->whereNull('revoked_at')->where('expires_at', '>', now())->count();
        if (! $this->entitlements->withinLimit($business, 'max_employees', $members + $pending)) {
            throw ValidationException::withMessages(['email' => __('Your plan’s team member limit has been reached.')]);
        }
        if ($business->memberships()->where('status', 'active')->whereHas('user', fn ($q) => $q->where('email', $email))->exists()) {
            throw ValidationException::withMessages(['email' => __('This person is already a team member.')]);
        }
        $validBranches = $business->branches()->whereIn('id', $branchIds)->pluck('id')->all();

        $token = Str::random(48);
        $inv = new Invitation(['email' => $email, 'role' => $role, 'branch_ids' => $validBranches,
            'invited_by' => $by->id, 'expires_at' => now()->addDays(7)]);
        $inv->business_id = $business->id;
        $inv->token_hash = hash('sha256', $token);
        $inv->save();

        Notification::route('mail', $email)->notify(new InvitationNotification($business, $token));
        $this->audit->business('employee.invited', $inv, ['email' => $email, 'role' => $role], $business->id);

        return [$inv, $token];
    }

    public function findPending(string $token): ?Invitation
    {
        $inv = Invitation::query()->where('token_hash', hash('sha256', $token))->first();

        return $inv && $inv->isPending() ? $inv : null;
    }

    public function accept(Invitation $inv, User $user): Membership
    {
        if (! $inv->isPending()) {
            throw ValidationException::withMessages(['token' => __('This invitation is no longer valid.')]);
        }
        if (Str::lower($user->email) !== $inv->email) {
            throw ValidationException::withMessages(['token' => __('This invitation was sent to a different email address.')]);
        }

        return DB::transaction(function () use ($inv, $user) {
            $m = Membership::query()->where('business_id', $inv->business_id)->where('user_id', $user->id)->first() ?? new Membership;
            $m->business_id = $inv->business_id;
            $m->user_id = $user->id;
            $m->role = $inv->role;
            $m->status = 'active';
            $m->invited_by = $inv->invited_by;
            $m->joined_at = now();
            $m->revoked_at = null;
            $m->save();
            $m->branches()->sync($inv->branch_ids ?? []);
            $inv->forceFill(['accepted_at' => now()])->save();
            $user->forceFill(['current_business_id' => $inv->business_id])->save();
            $this->audit->business('employee.joined', $m, ['user_id' => $user->id], $inv->business_id);

            return $m;
        });
    }

    public function revokeMember(Membership $m, User $by): void
    {
        if ($m->role === 'owner') {
            throw ValidationException::withMessages(['member' => __('The owner cannot be removed.')]);
        }
        $m->forceFill(['status' => 'revoked', 'revoked_at' => now()])->save();
        $this->audit->business('employee.revoked', $m, ['user_id' => $m->user_id], $m->business_id);
    }
}
