<?php

namespace Tests\Feature;

use App\Livewire\Admin\BusinessShow;
use App\Livewire\Admin\Cms;
use App\Livewire\Admin\Plans;
use App\Livewire\Admin\Releases;
use App\Livewire\Site\ContactForm;
use App\Models\ApkRelease;
use App\Models\CmsBlock;
use App\Models\Inquiry;
use App\Models\Plan;
use App\Models\SubscriptionInvoice;
use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Livewire\Livewire;
use Tests\TestCase;

/** Scenario 8: platform administration. */
class AdminTest extends TestCase
{
    private function admin(string $role = 'super_admin'): User
    {
        $u = User::factory()->create();
        $u->forceFill(['is_platform_admin' => true, 'platform_role' => $role])->save();

        return $u;
    }

    public function test_super_admin_configures_plans_without_code_changes(): void
    {
        $admin = $this->admin();
        Livewire::actingAs($admin)->test(Plans::class)->call('edit')
            ->set('form.slug', 'cafe-pro')->set('form.name_en', 'Café Pro')->set('form.name_km', 'កាហ្វេប្រូ')
            ->set('form.price', '9.50')->set('ent.max_branches', '2')->set('ent.online_store', true)
            ->call('save')->assertHasNoErrors();
        $p = Plan::where('slug', 'cafe-pro')->firstOrFail();
        $this->assertSame(950, $p->price_minor);
        $this->assertSame('2', $p->entitlementMap()['max_branches']);
        $this->assertSame('1', $p->entitlementMap()['online_store']);
        $this->assertDatabaseHas('audit_logs', ['scope' => 'platform', 'action' => 'plan.created']);
        $this->get(route('pricing'))->assertSee('Café Pro')->assertSee('$9.50');
    }

    public function test_support_admins_cannot_edit_plans(): void
    {
        Livewire::actingAs($this->admin('support'))->test(Plans::class)->assertForbidden();
    }

    public function test_admin_suspends_and_reactivates_a_business_with_audit(): void
    {
        [$b, $owner] = $this->makeBusiness();
        $admin = $this->admin();
        Livewire::actingAs($admin)->test(BusinessShow::class, ['business' => $b])->set('reason', 'Unpaid')->call('suspend');
        $this->assertSame('suspended', $b->fresh()->status);
        $this->actingAs($owner)->get(route('app.dashboard'))->assertForbidden();
        Livewire::actingAs($admin)->test(BusinessShow::class, ['business' => $b])->call('activate');
        $this->assertSame('active', $b->fresh()->status);
        $this->assertDatabaseHas('audit_logs', ['action' => 'business.suspended', 'business_id' => $b->id, 'user_id' => $admin->id]);
    }

    public function test_assigning_a_paid_plan_creates_an_invoice_that_counts_as_revenue_once_paid(): void
    {
        [$b] = $this->makeBusiness();
        $admin = $this->admin();
        Livewire::actingAs($admin)->test(BusinessShow::class, ['business' => $b])
            ->set('planId', (string) Plan::where('slug', 'starter')->value('id'))->set('planStatus', 'active')->set('months', '1')->call('assignPlan');
        $inv = SubscriptionInvoice::where('business_id', $b->id)->firstOrFail();
        $this->assertSame('pending', $inv->status);
        Livewire::actingAs($admin)->test(BusinessShow::class, ['business' => $b])->set('payInvoice', $inv->id)->set('payRef', 'ABA-123')->call('markPaid');
        $this->assertSame('paid', $inv->fresh()->status);
        $this->actingAs($admin)->get(route('admin.overview'))->assertOk()->assertSee('$5.00');
    }

    public function test_cms_edits_appear_on_the_public_site(): void
    {
        Livewire::actingAs($this->admin())->test(Cms::class)->call('editBlock', CmsBlock::where('key', 'hero')->value('id'))
            ->set('block.title_en', 'Sell smarter in Phnom Penh.')->call('saveBlock')->assertHasNoErrors();
        $this->get(route('home'))->assertSee('Sell smarter in Phnom Penh.');
    }

    public function test_contact_inquiries_reach_the_admin_inbox_and_bots_are_dropped(): void
    {
        Livewire::test(ContactForm::class)->set('name', 'Nita')->set('email', 'nita@shop.test')
            ->set('message', 'I run a café in Siem Reap and want KBI.')->call('send')->assertSet('sent', true);
        Livewire::test(ContactForm::class)->set('name', 'Bot')->set('email', 'b@b.test')->set('message', 'spam spam spam')
            ->set('website', 'http://spam')->call('send')->assertSet('sent', true);
        $this->assertSame(1, Inquiry::count());
        $this->actingAs($this->admin('support'))->get(route('admin.inbox'))->assertOk()->assertSee('Siem Reap');
    }

    public function test_apk_releases_are_validated_and_only_published_when_active(): void
    {
        Storage::fake('local');
        $admin = $this->admin();
        $this->get(route('download'))->assertDontSee('Download APK');

        $fake = UploadedFile::fake()->create('kbi.apk', 10);
        Livewire::actingAs($admin)->test(Releases::class)->set('apk', $fake)->set('form.version', '1.0.0')->set('form.build_number', '1')
            ->call('upload')->assertHasErrors('apk');

        $zipPath = tempnam(sys_get_temp_dir(), 'apk');
        $zip = new \ZipArchive;
        $zip->open($zipPath, \ZipArchive::OVERWRITE);
        $zip->addFromString('AndroidManifest.xml', '<manifest/>');
        $zip->close();
        $apk = UploadedFile::fake()->createWithContent('kbi.apk', file_get_contents($zipPath));
        Livewire::actingAs($admin)->test(Releases::class)->set('apk', $apk)->set('form.version', '1.2.0')->set('form.build_number', '12')
            ->set('form.activate', true)->call('upload')->assertHasNoErrors();

        $r = ApkRelease::firstOrFail();
        $this->assertTrue($r->is_active);
        $this->assertSame(64, strlen($r->checksum_sha256));
        auth()->logout();
        $this->get(route('download'))->assertSee('Download APK');
        $this->get(route('download.apk', $r))->assertOk();
        $this->assertSame(1, $r->fresh()->download_count);
    }

    public function test_create_admin_command_has_no_default_password(): void
    {
        $this->artisan('kbi:create-admin', ['email' => 'Root@KBI.test', '--no-interaction' => true])
            ->expectsOutputToContain('Generated password')->assertSuccessful();
        $u = User::where('email', 'root@kbi.test')->firstOrFail();
        $this->assertTrue($u->isPlatformAdmin());
        $this->assertFalse(\Hash::check('password', $u->password));
    }
}
