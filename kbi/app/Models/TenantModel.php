<?php

namespace App\Models;

use App\Support\BelongsToBusiness;
use Illuminate\Database\Eloquent\Model;

/**
 * Base for every business-owned record. business_id is never mass-assignable;
 * it is set from the bound tenant or through a Business relation.
 */
abstract class TenantModel extends Model
{
    use BelongsToBusiness;

    protected $guarded = ['id', 'business_id'];
}
