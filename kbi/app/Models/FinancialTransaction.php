<?php

namespace App\Models;

use App\Support\AppendOnly;

class FinancialTransaction extends TenantModel
{
    use AppendOnly;

    public const UPDATED_AT = null;

    protected function casts(): array
    {
        return ['occurred_at' => 'datetime'];
    }
}
