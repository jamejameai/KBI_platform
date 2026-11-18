<?php

namespace App\Livewire\Admin;

use App\Livewire\Admin\Concerns\AdminComponent;
use App\Models\Announcement;
use App\Models\CmsBlock;
use App\Services\AuditLogger;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;

#[Layout('components.layouts.admin')]
#[Title('Website content')]
class Cms extends Component
{
    use AdminComponent;

    #[Url]
    public string $page = 'home';

    public $blockId = null;

    public array $block = [];

    public $annId = null;

    public array $ann = [];

    public function editBlock($id = null): void
    {
        $b = $id ? CmsBlock::findOrFail($id) : null;
        $this->blockId = $b?->id ?? 'new';
        $this->block = ['page' => $b->page ?? $this->page, 'key' => $b->key ?? '', 'title_en' => (string) ($b->title_en ?? ''), 'title_km' => (string) ($b->title_km ?? ''),
            'body_en' => (string) ($b->body_en ?? ''), 'body_km' => (string) ($b->body_km ?? ''), 'sort' => $b->sort ?? 0, 'is_published' => $b->is_published ?? true];
    }

    public function saveBlock(AuditLogger $audit): void
    {
        $data = $this->validate(['block.page' => ['required', 'alpha_dash', 'max:40'], 'block.key' => ['required', 'alpha_dash', 'max:60'],
            'block.title_en' => ['nullable', 'string', 'max:250'], 'block.title_km' => ['nullable', 'string', 'max:250'],
            'block.body_en' => ['nullable', 'string', 'max:5000'], 'block.body_km' => ['nullable', 'string', 'max:5000'],
            'block.sort' => ['integer'], 'block.is_published' => ['boolean']])['block'];
        $b = $this->blockId === 'new' ? CmsBlock::create($data) : tap(CmsBlock::findOrFail((int) $this->blockId))->update($data);
        $audit->platform('cms.block_saved', $b, ['page' => $b->page, 'key' => $b->key]);
        $this->blockId = null;
        $this->toast('Content saved.');
    }

    public function deleteBlock(int $id, AuditLogger $audit): void
    {
        $b = CmsBlock::findOrFail($id);
        $audit->platform('cms.block_deleted', $b, ['page' => $b->page, 'key' => $b->key]);
        $b->delete();
    }

    public function editAnn($id = null): void
    {
        $a = $id ? Announcement::findOrFail($id) : null;
        $this->annId = $a?->id ?? 'new';
        $this->ann = ['title_en' => $a->title_en ?? '', 'title_km' => (string) ($a->title_km ?? ''), 'body_en' => (string) ($a->body_en ?? ''),
            'body_km' => (string) ($a->body_km ?? ''), 'audience' => $a->audience ?? 'public', 'is_published' => $a->is_published ?? false];
    }

    public function saveAnn(AuditLogger $audit): void
    {
        $data = $this->validate(['ann.title_en' => ['required', 'string', 'max:250'], 'ann.title_km' => ['nullable', 'string', 'max:250'],
            'ann.body_en' => ['nullable', 'string', 'max:5000'], 'ann.body_km' => ['nullable', 'string', 'max:5000'],
            'ann.audience' => ['required', 'in:public,businesses'], 'ann.is_published' => ['boolean']])['ann'];
        $data['published_at'] = $data['is_published'] ? now() : null;
        $a = $this->annId === 'new' ? Announcement::create($data) : tap(Announcement::findOrFail((int) $this->annId))->update($data);
        $audit->platform('cms.announcement_saved', $a);
        $this->annId = null;
        $this->toast('Announcement saved.');
    }

    public function render()
    {
        return view('livewire.admin.cms', [
            'pages' => CmsBlock::query()->distinct()->orderBy('page')->pluck('page')->merge(['home', 'faq', 'features', 'about', 'solutions'])->unique()->values(),
            'blocks' => CmsBlock::where('page', $this->page)->orderBy('sort')->get(),
            'announcements' => Announcement::latest()->get(),
        ]);
    }
}
