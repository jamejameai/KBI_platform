<?php

namespace App\Livewire\Admin\Concerns;

/** Shared by platform-admin components (route + persistent middleware enforce the boundary). */
trait AdminComponent
{
    public function bootAdminComponent(): void
    {
        abort_unless(auth()->user()?->isPlatformAdmin(), 404);
    }

    protected function requireSuper(): void
    {
        abort_unless(auth()->user()->platform_role === 'super_admin', 403);
    }

    protected function toast(string $message, string $type = 'success'): void
    {
        $this->dispatch('toast', message: $message, type: $type);
    }
}
