<?php

namespace App\Services;

use App\Models\AuditLog;
use App\Support\CurrentBusiness;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Str;

/** Append-only activity trail for businesses, the platform, and security events. */
class AuditLogger
{
    public function business(string $action, ?Model $subject = null, array $props = [], ?int $businessId = null): void
    {
        $this->write('business', $action, $subject, $props, $businessId ?? app(CurrentBusiness::class)->id());
    }

    public function platform(string $action, ?Model $subject = null, array $props = [], ?int $businessId = null): void
    {
        $this->write('platform', $action, $subject, $props, $businessId);
    }

    public function security(string $action, array $props = [], ?int $userId = null): void
    {
        $this->write('security', $action, null, $props, null, $userId);
    }

    private function write(string $scope, string $action, ?Model $subject, array $props, ?int $businessId, ?int $userId = null): void
    {
        $req = request();
        AuditLog::create([
            'scope' => $scope,
            'action' => $action,
            'business_id' => $businessId,
            'user_id' => $userId ?? auth()->id(),
            'subject_type' => $subject ? class_basename($subject) : null,
            'subject_id' => $subject?->getKey(),
            'properties' => $props ?: null,
            'ip_address' => $req?->ip(),
            'user_agent' => $req ? Str::limit((string) $req->userAgent(), 250, '') : null,
        ]);
    }
}
