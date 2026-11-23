<?php

namespace App\Http\Controllers;

use App\Models\Announcement;
use App\Models\ApkRelease;
use App\Models\BusinessType;
use App\Models\CmsBlock;
use App\Models\Plan;

class SiteController extends Controller
{
    private function plans()
    {
        return Plan::query()->where('is_active', true)->where('is_public', true)->orderBy('sort')->with('entitlements')->get();
    }

    public function home()
    {
        return view('site.home', [
            'cms' => CmsBlock::forPage('home'),
            'faq' => CmsBlock::forPage('faq'),
            'plans' => $this->plans(),
            'announcement' => Announcement::query()->visible('public')->first(),
            'release' => ApkRelease::current(),
            'types' => BusinessType::query()->orderBy('sort')->get(),
        ]);
    }

    public function features()
    {
        return view('site.features', ['cms' => CmsBlock::forPage('features')]);
    }

    public function solutions()
    {
        return view('site.solutions', ['types' => BusinessType::query()->orderBy('sort')->get(), 'cms' => CmsBlock::forPage('solutions')]);
    }

    public function pricing()
    {
        return view('site.pricing', ['plans' => $this->plans(), 'faq' => CmsBlock::forPage('faq')]);
    }

    public function about()
    {
        return view('site.about', ['cms' => CmsBlock::forPage('about')]);
    }

    public function contact()
    {
        return view('site.contact');
    }

    public function demo()
    {
        return view('site.demo');
    }

    public function download()
    {
        return view('site.download', ['release' => ApkRelease::current()]);
    }
}
