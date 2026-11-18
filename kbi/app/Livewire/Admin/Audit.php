<?php

namespace App\Livewire\Admin;

use App\Livewire\Admin\Concerns\AdminComponent;
use App\Models\AuditLog;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;
use Livewire\WithPagination;

/** Platform and security events. Business-internal activity stays in each business. */
#[Layout('components.layouts.admin')]
#[Title('Audit log')]
class Audit extends Component
{
    use AdminComponent, WithPagination;

    #[Url(except: 'platform')]
    public string $scope = 'platform';

    #[Url(except: '')]
    public string $action = '';

    public function updating(): void
    {
        $this->resetPage();
    }

    public function render()
    {
        return view('livewire.admin.audit', [
            'logs' => AuditLog::query()->with(['user', 'business'])->where('scope', in_array($this->scope, ['platform', 'security'], true) ? $this->scope : 'platform')
                ->when(trim($this->action) !== '', fn ($q) => $q->where('action', 'like', '%'.str_replace(['%', '_'], ['\%', '\_'], trim($this->action)).'%'))
                ->latest('id')->paginate(50),
        ]);
    }
}
