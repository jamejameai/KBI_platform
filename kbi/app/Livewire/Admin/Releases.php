<?php

namespace App\Livewire\Admin;

use App\Livewire\Admin\Concerns\AdminComponent;
use App\Models\ApkRelease;
use App\Services\AuditLogger;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Component;
use Livewire\WithFileUploads;

/** Android APK distribution. The public download page appears only when an active release exists. */
#[Layout('components.layouts.admin')]
#[Title('App releases')]
class Releases extends Component
{
    use AdminComponent, WithFileUploads;

    public $apk;

    public array $form = ['version' => '', 'build_number' => '', 'notes_en' => '', 'notes_km' => '', 'activate' => true];

    public function boot(): void
    {
        $this->requireSuper();
    }

    public function upload(AuditLogger $audit): void
    {
        $this->validate([
            'apk' => ['required', 'file', 'max:'.config('kbi.uploads.apk_max_kb')],
            'form.version' => ['required', 'regex:/^\d+\.\d+\.\d+([.-][A-Za-z0-9]+)?$/'],
            'form.build_number' => ['required', 'integer', 'min:1', 'unique:apk_releases,build_number'],
            'form.notes_en' => ['nullable', 'string', 'max:3000'], 'form.notes_km' => ['nullable', 'string', 'max:3000'],
        ]);
        // Verify it is really an APK: extension + ZIP signature + AndroidManifest entry.
        if (strtolower($this->apk->getClientOriginalExtension()) !== 'apk' || ! $this->looksLikeApk($this->apk->getRealPath())) {
            throw ValidationException::withMessages(['apk' => 'This file is not a valid Android APK.']);
        }
        $path = $this->apk->storeAs('releases', 'kbi-'.$this->form['build_number'].'-'.Str::random(8).'.apk', 'local');
        $release = ApkRelease::create([
            'version' => $this->form['version'], 'build_number' => (int) $this->form['build_number'],
            'notes_en' => $this->form['notes_en'] ?: null, 'notes_km' => $this->form['notes_km'] ?: null,
            'file_path' => $path, 'file_size' => $this->apk->getSize(), 'checksum_sha256' => hash_file('sha256', $this->apk->getRealPath()),
            'released_at' => now(), 'is_active' => false, 'uploaded_by' => auth()->id(),
        ]);
        if ($this->form['activate']) {
            $this->activate($release->id, $audit);
        }
        $audit->platform('release.uploaded', $release, ['version' => $release->version]);
        $this->reset('apk', 'form');
        $this->form['activate'] = true;
        $this->toast('Release uploaded.');
    }

    private function looksLikeApk(string $path): bool
    {
        if (file_get_contents($path, false, null, 0, 4) !== "PK\x03\x04" || ! class_exists(\ZipArchive::class)) {
            return false;
        }
        $zip = new \ZipArchive;
        if ($zip->open($path) !== true) {
            return false;
        }
        $ok = $zip->locateName('AndroidManifest.xml') !== false;
        $zip->close();

        return $ok;
    }

    public function activate(int $id, AuditLogger $audit): void
    {
        ApkRelease::query()->update(['is_active' => false]);
        $r = ApkRelease::findOrFail($id);
        $r->update(['is_active' => true]);
        $audit->platform('release.activated', $r);
    }

    public function deactivate(int $id): void
    {
        ApkRelease::findOrFail($id)->update(['is_active' => false]);
    }

    public function render()
    {
        return view('livewire.admin.releases', ['releases' => ApkRelease::latest('build_number')->get()]);
    }
}
