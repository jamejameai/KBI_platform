<?php

namespace App\Livewire\Admin;

use App\Livewire\Admin\Concerns\AdminComponent;
use App\Models\AiUsageRecord;
use App\Models\Business;
use App\Models\Inquiry;
use App\Models\Order;
use App\Models\Subscription;
use App\Models\SubscriptionInvoice;
use App\Models\SupportRequest;
use App\Models\User;
use App\Services\Ai\AssistantService;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Component;

/** Platform metrics are counts and subscription revenue only — never merchant sales figures. */
#[Layout('components.layouts.admin')]
#[Title('Platform overview')]
class Overview extends Component
{
    use AdminComponent;

    private function health(AssistantService $ai): array
    {
        $db = rescue(fn () => (bool) DB::select('select 1'), false, false);
        $storage = rescue(fn () => Storage::disk('local')->put('.health', (string) now()) && Storage::disk('local')->delete('.health'), false, false);
        $failed = rescue(fn () => DB::table('failed_jobs')->count(), 0, false);

        return [
            ['Database', $db, $db ? 'Connected ('.config('database.default').')' : 'Unreachable'],
            ['Storage', $storage, $storage ? 'Writable' : 'Not writable'],
            ['Queue', $failed === 0, config('queue.default').' · '.$failed.' failed jobs'],
            ['Realtime', config('broadcasting.default') === 'reverb', config('broadcasting.default') === 'reverb' ? 'Reverb' : 'Disabled — screens use polling'],
            ['AI provider', count($ai->providers()) > 0, count($ai->providers()) ? config('services.ai.provider').' · '.config('services.groq.model') : 'Not configured — offline analysis'],
            ['Mail', ! in_array(config('mail.default'), ['log', 'array'], true), config('mail.default')],
            ['Debug mode', ! config('app.debug'), config('app.debug') ? 'ON — disable in production' : 'Off'],
        ];
    }

    public function render(AssistantService $ai)
    {
        $month = now()->startOfMonth();

        return view('livewire.admin.overview', [
            'businesses' => ['total' => Business::count(), 'active' => Business::where('status', 'active')->count(),
                'suspended' => Business::where('status', 'suspended')->count(), 'new7' => Business::where('created_at', '>=', now()->subDays(7))->count(),
                'new30' => Business::where('created_at', '>=', now()->subDays(30))->count()],
            'users' => User::count(),
            'subs' => Subscription::query()->whereIn('subscriptions.id', Subscription::query()->selectRaw('MAX(id)')->groupBy('business_id'))
                ->join('plans', 'plans.id', '=', 'subscriptions.plan_id')->groupBy('plans.name_en', 'subscriptions.status')
                ->selectRaw('plans.name_en plan, subscriptions.status, COUNT(*) c')->get(),
            'revenue' => ['month' => (int) SubscriptionInvoice::where('status', 'paid')->where('paid_at', '>=', $month)->sum('amount_minor'),
                'all' => (int) SubscriptionInvoice::where('status', 'paid')->sum('amount_minor'),
                'pending' => (int) SubscriptionInvoice::where('status', 'pending')->sum('amount_minor')],
            'orders30' => Order::withoutGlobalScopes()->where('created_at', '>=', now()->subDays(30))->count(),
            'ordersByChannel' => Order::withoutGlobalScopes()->where('created_at', '>=', now()->subDays(30))->groupBy('channel')->selectRaw('channel, COUNT(*) c')->pluck('c', 'channel'),
            'ai' => AiUsageRecord::query()->where('created_at', '>=', $month)->selectRaw('scope, status, COUNT(*) c, SUM(prompt_tokens + completion_tokens) t')->groupBy('scope', 'status')->get(),
            'inbox' => ['inquiries' => Inquiry::where('status', 'new')->count(), 'support' => SupportRequest::where('status', 'open')->count()],
            'health' => $this->health($ai),
            'recent' => Business::query()->with(['type', 'owner'])->latest()->limit(8)->get(),
        ]);
    }
}
