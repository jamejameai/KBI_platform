<?php

namespace App\Livewire\Admin;

use App\Livewire\Admin\Concerns\AdminComponent;
use App\Models\Inquiry;
use App\Models\SupportRequest;
use App\Services\AuditLogger;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;

#[Layout('components.layouts.admin')]
#[Title('Inbox')]
class Inbox extends Component
{
    use AdminComponent;

    #[Url]
    public string $tab = 'inquiries';

    public $replyId = null;

    public string $reply = '';

    public function setInquiry(int $id, string $status, AuditLogger $audit): void
    {
        abort_unless(in_array($status, ['new', 'in_progress', 'closed'], true), 422);
        $i = Inquiry::findOrFail($id);
        $i->forceFill(['status' => $status, 'handled_by' => auth()->id()])->save();
        $audit->platform('inquiry.'.$status, $i);
    }

    public function sendReply(AuditLogger $audit): void
    {
        $this->validate(['reply' => ['required', 'string', 'max:3000']]);
        $r = SupportRequest::findOrFail((int) $this->replyId);
        $r->forceFill(['admin_reply' => $this->reply, 'status' => 'answered', 'replied_by' => auth()->id(), 'replied_at' => now()])->save();
        $audit->platform('support.replied', $r, [], $r->business_id);
        $this->reset('replyId', 'reply');
        $this->toast('Reply sent.');
    }

    public function close(int $id): void
    {
        SupportRequest::findOrFail($id)->forceFill(['status' => 'closed'])->save();
    }

    public function render()
    {
        return view('livewire.admin.inbox', [
            'inquiries' => $this->tab === 'inquiries' ? Inquiry::latest()->limit(100)->get() : collect(),
            'requests' => $this->tab === 'support' ? SupportRequest::with(['business', 'user'])->latest()->limit(100)->get() : collect(),
            'replying' => $this->replyId ? SupportRequest::find((int) $this->replyId) : null,
        ]);
    }
}
