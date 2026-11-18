<?php

namespace App\Livewire\Portal;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Announcement;
use App\Models\SupportRequest;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Component;

#[Layout('components.layouts.portal')]
#[Title('Help & support')]
class Support extends Component
{
    use InteractsWithBusiness;

    public string $subject = '';

    public string $body = '';

    public function send(): void
    {
        $this->validate(['subject' => ['required', 'string', 'max:150'], 'body' => ['required', 'string', 'max:3000']]);
        $r = new SupportRequest(['subject' => $this->subject, 'body' => $this->body]);
        $r->business_id = $this->business()->id;
        $r->user_id = auth()->id();
        $r->save();
        $this->reset('subject', 'body');
        $this->toast(__('Message sent to the KBI team.'));
    }

    public function render()
    {
        return view('livewire.portal.support', [
            'requests' => SupportRequest::query()->where('business_id', $this->business()->id)->where('user_id', auth()->id())->latest()->limit(30)->get(),
            'announcements' => Announcement::query()->visible('businesses')->limit(5)->get(),
        ]);
    }
}
