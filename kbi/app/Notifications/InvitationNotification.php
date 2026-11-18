<?php

namespace App\Notifications;

use App\Models\Business;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class InvitationNotification extends Notification
{
    public function __construct(private Business $business, private string $token) {}

    public function via(object $notifiable): array
    {
        return ['mail'];
    }

    public function toMail(object $notifiable): MailMessage
    {
        return (new MailMessage)
            ->subject(__('You are invited to join :shop on KBI', ['shop' => $this->business->name]))
            ->line(__(':shop has invited you to join their team on KBI.', ['shop' => $this->business->name]))
            ->action(__('Accept invitation'), route('invitation.show', $this->token))
            ->line(__('This invitation expires in 7 days.'));
    }
}
