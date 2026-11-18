<?php

namespace App\Services;

use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

/**
 * Re-encodes uploaded images (strips metadata, bounds dimensions) to keep
 * public menus fast on low-bandwidth connections. Uses GD; falls back to the
 * original file only if GD cannot decode it (upload validation has already
 * restricted MIME types).
 */
class ImageOptimizer
{
    public function storePublic(UploadedFile $file, string $dir, int $maxSide = 1200): string
    {
        $path = $dir.'/'.Str::random(32).'.webp';
        $data = $this->encode($file->getRealPath(), $maxSide);
        if ($data === null) {
            return $file->store($dir, 'public');
        }
        Storage::disk('public')->put($path, $data);

        return $path;
    }

    private function encode(string $src, int $maxSide): ?string
    {
        if (! function_exists('imagecreatefromstring') || ! function_exists('imagewebp')) {
            return null;
        }
        $img = @imagecreatefromstring((string) file_get_contents($src));
        if (! $img) {
            return null;
        }
        $w = imagesx($img);
        $h = imagesy($img);
        $scale = min(1, $maxSide / max($w, $h));
        if ($scale < 1) {
            $nw = (int) round($w * $scale);
            $nh = (int) round($h * $scale);
            $dst = imagecreatetruecolor($nw, $nh);
            imagealphablending($dst, false);
            imagesavealpha($dst, true);
            imagecopyresampled($dst, $img, 0, 0, 0, 0, $nw, $nh, $w, $h);
            imagedestroy($img);
            $img = $dst;
        }
        ob_start();
        imagewebp($img, null, 78);
        imagedestroy($img);

        return (string) ob_get_clean();
    }
}
