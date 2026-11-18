<?php

namespace App\Http\Controllers;

use App\Models\DiningTable;
use BaconQrCode\Renderer\Image\SvgImageBackEnd;
use BaconQrCode\Renderer\ImageRenderer;
use BaconQrCode\Renderer\RendererStyle\RendererStyle;
use BaconQrCode\Writer;

class TableQrController extends Controller
{
    public static function svgFor(string $url, int $size = 320): string
    {
        $writer = new Writer(new ImageRenderer(new RendererStyle($size, 1), new SvgImageBackEnd));

        return $writer->writeString($url);
    }

    /** Tenant scope makes another business's table a 404. */
    public function svg(string $table)
    {
        $t = DiningTable::query()->findOrFail($table);

        return response(self::svgFor($t->menuUrl()), 200, [
            'Content-Type' => 'image/svg+xml',
            'Content-Disposition' => 'inline; filename="table-'.preg_replace('/[^A-Za-z0-9-]/', '', $t->name).'.svg"',
            'Cache-Control' => 'private, max-age=60',
        ]);
    }

    public function print()
    {
        $tables = DiningTable::query()->where('is_active', true)->orderBy('name')->get();

        return view('portal.tables-print', ['tables' => $tables]);
    }
}
