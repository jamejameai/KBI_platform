<?php

namespace App\Support;

use App\Models\Membership;

/**
 * Resolves effective permissions for a membership: role defaults plus
 * per-member grant/revoke overrides set by the owner.
 */
final class Permissions
{
    public static function for(?Membership $m): array
    {
        if (! $m || $m->status !== 'active') {
            return [];
        }
        $all = config('kbi.permissions');
        $role = config('kbi.roles.'.$m->role, []);
        $perms = in_array('*', $role, true) ? $all : $role;
        if ($m->role !== 'owner') {
            $over = $m->permissions ?? [];
            $perms = array_merge($perms, array_intersect($over['grant'] ?? [], $all));
            $perms = array_diff($perms, $over['revoke'] ?? []);
            // Owner-only powers can never be granted to members.
            $perms = array_diff($perms, ['employees.manage', 'settings.manage']);
            if ($m->role === 'manager' && in_array('employees.manage', $over['grant'] ?? [], true)) {
                $perms[] = 'employees.manage';
            }
        }

        return array_values(array_unique($perms));
    }

    public static function allows(?Membership $m, string $permission): bool
    {
        return in_array($permission, self::for($m), true);
    }
}
