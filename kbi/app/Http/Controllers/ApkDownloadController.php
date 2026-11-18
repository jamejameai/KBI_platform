<?php

namespace App\Http\Controllers;

use App\Models\ApkRelease;
use Illuminate\Support\Facades\Storage;

class ApkDownloadController extends Controller
{
    public function __invoke(ApkRelease $release)
    {
        abort_unless($release->is_active && Storage::disk('local')->exists($release->file_path), 404);
        $release->increment('download_count');

        return Storage::disk('local')->download($release->file_path, "kbi-{$release->version}-{$release->build_number}.apk", [
            'Content-Type' => 'application/vnd.android.package-archive',
        ]);
    }
}
