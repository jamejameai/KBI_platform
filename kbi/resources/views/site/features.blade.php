<x-layouts.site :title="__('Features')" :description="__('Point of sale, inventory, QR ordering, kitchen display, finance reports, debt book and an AI assistant — everything KBI does.')">
    <section class="mx-auto max-w-6xl px-5 pt-16 sm:pt-24 pb-10 text-center">
        <p class="eyebrow">{{ __('Features') }}</p>
        <h1 class="mt-3 text-[40px] sm:text-[56px] font-bold tracking-tight leading-tight">{{ __('Everything a Cambodian business runs on.') }}</h1>
        <p class="mt-4 text-lg text-muted max-w-2xl mx-auto">{{ __('Not just accounting — the daily tools you use to sell, cook, stock and get paid, connected to the numbers that tell you how you are doing.') }}</p>
    </section>
    @foreach ([
        [__('Sell'), [['shopping-cart', __('Point of sale'), __('Tap or scan to sell. Discounts with permission, cash in dollars or riel with change, KHQR and bank transfer recorded with references.')],
            ['receipt', __('One order engine'), __('POS, QR table and online orders share the same rules, prices and history — no double entry.')],
            ['chef-hat', __('Kitchen display'), __('New orders appear instantly with an alert. Timers, special instructions and modifiers in large type.')],
            ['banknote', __('Cash drawer'), __('Open with a float, close with a count. KBI shows exactly what should be in the drawer.')]]],
        [__('Stock'), [['package', __('Products & variants'), __('Khmer and English names, photos, SKUs, barcodes, sizes and colours, cost and selling price.')],
            ['boxes', __('Inventory you can trust'), __('Every change is recorded: sales, purchases, adjustments and transfers between branches.')],
            ['truck', __('Suppliers & purchases'), __('Receive stock with its cost; KBI keeps a weighted average cost for accurate profit.')],
            ['bell', __('Low-stock alerts'), __('Set a minimum per item and see what to reorder — or ask the assistant.')]]],
        [__('Money'), [['chart-column', __('Reports'), __('Revenue, cost of goods, gross and net profit estimates, cash flow and payment methods for any period.')],
            ['book-open', __('Debt book'), __('Track customers who buy on credit, record partial payments and send reminders in Khmer.')],
            ['wallet', __('Expenses'), __('Record expenses in dollars or riel with a photo of the receipt. Each one keeps its exchange rate.')],
            ['download', __('Exports'), __('Download products and reports as CSV for Excel — on every plan, always.')]]],
        [__('Customers'), [['qr-code', __('QR table ordering'), __('Each table has its own QR. Guests choose size, sugar and ice, add notes and order — no app.')],
            ['store', __('Online store'), __('A link for pickup or delivery orders, sent straight to your kitchen.')],
            ['users', __('Customer profiles'), __('Purchase history, balances and notes for every regular.')],
            ['send', __('Telegram alerts'), __('Get new orders in your Telegram group, configured per business.')]]],
    ] as [$group, $items])
        <section class="mx-auto max-w-6xl px-5 py-12 border-t border-line" aria-label="{{ $group }}">
            <div class="grid lg:grid-cols-[200px_1fr] gap-8">
                <h2 class="text-2xl font-bold" x-data x-reveal>{{ $group }}</h2>
                <div class="grid sm:grid-cols-2 gap-x-10 gap-y-8">
                    @foreach ($items as $i => [$icon, $title, $text])
                        <div x-data x-reveal style="transition-delay: {{ $i * 50 }}ms">{{ icon_svg($icon, 'h-6 w-6') }}<h3 class="mt-3 font-semibold">{{ $title }}</h3><p class="mt-1 text-[15px] text-muted">{{ $text }}</p></div>
                    @endforeach
                </div>
            </div>
        </section>
    @endforeach
    <section class="mx-auto max-w-6xl px-5 py-12 border-t border-line">
        <div class="grid lg:grid-cols-[200px_1fr] gap-8">
            <h2 class="text-2xl font-bold">{{ __('Trust') }}</h2>
            <ul class="grid sm:grid-cols-2 gap-x-10 gap-y-4 text-[15px]">
                @foreach ([__('Each business’s data is isolated from every other business.'), __('Staff only see the modules and branches you allow.'), __('Financial and stock history is never silently edited — corrections are recorded.'),
                    __('KBI staff cannot see your finances unless you grant time-limited access.'), __('Digital payments are only marked paid after verification.'), __('Khmer and English throughout, including receipts.')] as $line)
                    <li class="flex gap-3">{{ icon_svg('check', 'h-5 w-5 shrink-0 mt-0.5') }}{{ $line }}</li>
                @endforeach
            </ul>
        </div>
    </section>
    <div class="text-center pt-8"><a href="{{ route('register') }}" class="btn btn-primary btn-lg">{{ __('Start free') }}</a></div>
</x-layouts.site>
