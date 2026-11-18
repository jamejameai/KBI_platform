<?php

namespace App\Livewire\Site;

use App\Models\Inquiry;
use Illuminate\Support\Facades\RateLimiter;
use Livewire\Component;

class ContactForm extends Component
{
    public string $name = '';

    public string $email = '';

    public string $phone = '';

    public string $business_name = '';

    public string $message = '';

    /** Honeypot — real people never fill this. */
    public string $website = '';

    public bool $sent = false;

    public function send(): void
    {
        if ($this->website !== '') {
            $this->sent = true; // silently drop bots

            return;
        }
        $data = $this->validate([
            'name' => ['required', 'string', 'max:120'], 'email' => ['nullable', 'required_without:phone', 'email:rfc', 'max:190'],
            'phone' => ['nullable', 'required_without:email', 'string', 'max:32'], 'business_name' => ['nullable', 'string', 'max:120'],
            'message' => ['required', 'string', 'min:10', 'max:3000'],
        ]);
        if (RateLimiter::tooManyAttempts('contact:'.request()->ip(), 5)) {
            $this->addError('message', __('Too many messages. Please try again later.'));

            return;
        }
        RateLimiter::hit('contact:'.request()->ip(), 3600);
        Inquiry::create($data);
        $this->sent = true;
    }

    public function render()
    {
        return view('livewire.site.contact-form');
    }
}
