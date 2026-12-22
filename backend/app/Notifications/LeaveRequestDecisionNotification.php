<?php

namespace App\Notifications;

use Illuminate\Bus\Queueable;
use Illuminate\Notifications\Notification;

class LeaveRequestDecisionNotification extends Notification
{
    use Queueable;

    public function __construct(
        private readonly string $status,
        private readonly int $requestId,
        private readonly ?string $comment = null,
    ) {
    }

    public function via(object $notifiable): array
    {
        return ['database'];
    }

    public function toDatabase(object $notifiable): array
    {
        $approved = $this->status === 'approved';

        return [
            'type' => $approved ? 'request_approved' : 'request_rejected',
            'title' => $approved ? 'Demande acceptée' : 'Demande refusée',
            'body' => $approved
                ? 'Votre demande a été acceptée.'
                : 'Votre demande a été refusée : '.$this->comment,
            'request_id' => $this->requestId,
        ];
    }
}
