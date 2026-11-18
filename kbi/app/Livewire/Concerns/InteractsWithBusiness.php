<?php

namespace App\Livewire\Concerns;

use App\Models\Business;
use App\Models\Membership;
use App\Support\CurrentBusiness;
use App\Support\Permissions;

/**
 * Shared by every portal component. The tenant is bound by the persistent
 * EnsureBusinessMember middleware on the initial request and on every Livewire
 * update; actions must still call authorizeTo() — hidden buttons are not security.
 */
trait InteractsWithBusiness
{
    public function bootInteractsWithBusiness(): void
    {
        abort_unless(app(CurrentBusiness::class)->has(), 403);
        // Components declare the permission their screen needs; it is re-checked on
        // every Livewire request, independently of route middleware.
        if (property_exists($this, 'permission') && $this->permission) {
            $this->authorizeTo($this->permission);
        }
    }

    protected function business(): Business
    {
        return app(CurrentBusiness::class)->get();
    }

    protected function membership(): Membership
    {
        return app(CurrentBusiness::class)->membership();
    }

    protected function can(string $permission): bool
    {
        return Permissions::allows($this->membership(), $permission);
    }

    protected function authorizeTo(string $permission): void
    {
        abort_unless($this->can($permission), 403, __('You do not have permission to do this.'));
    }

    /** null = all branches */
    protected function branchIds(): ?array
    {
        return $this->membership()->branchIds();
    }

    protected function toast(string $message, string $type = 'success'): void
    {
        $this->dispatch('toast', message: $message, type: $type);
    }

    protected function currency(): string
    {
        return $this->business()->base_currency;
    }
}
