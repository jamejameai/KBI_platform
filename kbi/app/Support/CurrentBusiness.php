<?php

namespace App\Support;

use App\Models\Business;
use App\Models\Membership;
use RuntimeException;

/**
 * Request-scoped tenant context. Bound by the EnsureBusinessMember middleware
 * after membership verification. While bound, every model using
 * BelongsToBusiness is automatically filtered to this business.
 */
final class CurrentBusiness
{
    private ?Business $business = null;

    private ?Membership $membership = null;

    public function set(Business $business, ?Membership $membership = null): void
    {
        $this->business = $business;
        $this->membership = $membership;
    }

    public function clear(): void
    {
        $this->business = null;
        $this->membership = null;
    }

    public function has(): bool
    {
        return $this->business !== null;
    }

    public function id(): ?int
    {
        return $this->business?->id;
    }

    public function get(): Business
    {
        return $this->business ?? throw new RuntimeException('No business bound to this request.');
    }

    public function membership(): ?Membership
    {
        return $this->membership;
    }

    /** Run a callback with a business temporarily bound (public menu, jobs). */
    public function runAs(Business $business, callable $callback): mixed
    {
        $prevB = $this->business;
        $prevM = $this->membership;
        $this->set($business);
        try {
            return $callback();
        } finally {
            $this->business = $prevB;
            $this->membership = $prevM;
        }
    }
}
