<?php

namespace App\Http\Controllers;

use App\Models\Expense;
use Illuminate\Support\Facades\Storage;

/** Private files are never public URLs; each download is authorised here. */
class FileController extends Controller
{
    public function expenseReceipt(string $expense)
    {
        $e = Expense::query()->findOrFail($expense); // tenant-scoped
        abort_unless($e->receipt_path && Storage::disk('local')->exists($e->receipt_path), 404);

        return Storage::disk('local')->response($e->receipt_path, 'receipt-'.$e->id.'.'.pathinfo($e->receipt_path, PATHINFO_EXTENSION), [
            'Cache-Control' => 'private, no-store',
            'X-Content-Type-Options' => 'nosniff',
        ]);
    }
}
