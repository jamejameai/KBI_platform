<?php

namespace Database\Seeders;

use App\Models\BusinessType;
use App\Models\CmsBlock;
use App\Models\Plan;
use Illuminate\Database\Seeder;

/**
 * Platform reference data (safe for every environment, idempotent).
 * Plans and prices are initial values the platform admin can change later.
 */
class ReferenceDataSeeder extends Seeder
{
    public function run(): void
    {
        $types = [
            ['restaurant', 'Restaurant & café', 'ភោជនីយដ្ឋាន និងហាងកាហ្វេ', ['menu', 'tables', 'kitchen', 'variants', 'delivery']],
            ['beverage', 'Beverage shop', 'ហាងភេសជ្ជៈ', ['menu', 'tables', 'kitchen', 'variants', 'delivery']],
            ['grocery', 'Grocery & mini-mart', 'ហាងលក់គ្រឿងទេស និងម៉ាតតូច', ['barcode', 'variants', 'delivery']],
            ['retail', 'Retail shop', 'ហាងលក់រាយ', ['barcode', 'variants', 'menu']],
            ['clothing', 'Clothing store', 'ហាងសម្លៀកបំពាក់', ['variants', 'barcode', 'menu']],
            ['electronics', 'Electronics store', 'ហាងគ្រឿងអេឡិចត្រូនិក', ['variants', 'barcode']],
            ['salon', 'Beauty salon', 'ហាងសម្អាងការ', ['appointments']],
            ['services', 'Service business', 'អាជីវកម្មសេវាកម្ម', ['appointments']],
            ['other', 'Other business', 'អាជីវកម្មផ្សេងៗ', ['variants']],
        ];
        foreach ($types as $i => [$key, $en, $km, $caps]) {
            BusinessType::query()->updateOrCreate(['key' => $key], ['name_en' => $en, 'name_km' => $km, 'capabilities' => $caps, 'sort' => $i]);
        }

        $plans = [
            ['free', 'Free', 'ឥតគិតថ្លៃ', 'For trying KBI and very small shops.', 'សម្រាប់សាកល្បង និងហាងតូចៗ។', 0, 0, true,
                ['max_branches' => '1', 'max_employees' => '2', 'max_products' => '50', 'ai_messages_per_month' => '20', 'digital_menu' => '1', 'online_store' => '0', 'telegram_mini_app' => '1', 'kitchen_display' => '0']],
            ['starter', 'Starter', 'ចាប់ផ្តើម', 'Everything a single shop needs.', 'អ្វីៗដែលហាងមួយត្រូវការ។', 500, 14, false,
                ['max_branches' => '1', 'max_employees' => '5', 'max_products' => '300', 'ai_messages_per_month' => '200', 'digital_menu' => '1', 'online_store' => '1', 'telegram_mini_app' => '1', 'kitchen_display' => '1']],
            ['professional', 'Professional', 'អាជីព', 'For busy shops with a team and branches.', 'សម្រាប់ហាងមមាញឹក មានបុគ្គលិក និងសាខា។', 1200, 14, false,
                ['max_branches' => '3', 'max_employees' => '15', 'max_products' => null, 'ai_messages_per_month' => '1000', 'digital_menu' => '1', 'online_store' => '1', 'telegram_mini_app' => '1', 'kitchen_display' => '1']],
            ['business-plus', 'Business Plus', 'អាជីវកម្មបូក', 'For growing chains.', 'សម្រាប់អាជីវកម្មដែលកំពុងរីកចម្រើន។', 2500, 14, false,
                ['max_branches' => '10', 'max_employees' => null, 'max_products' => null, 'ai_messages_per_month' => null, 'digital_menu' => '1', 'online_store' => '1', 'telegram_mini_app' => '1', 'kitchen_display' => '1']],
        ];
        foreach ($plans as $i => [$slug, $en, $km, $den, $dkm, $price, $trial, $default, $ent]) {
            $plan = Plan::query()->firstOrCreate(['slug' => $slug], [
                'name_en' => $en, 'name_km' => $km, 'description_en' => $den, 'description_km' => $dkm, 'price_minor' => $price,
                'currency' => 'USD', 'billing_period_months' => 1, 'trial_days' => $trial, 'is_active' => true, 'is_public' => true,
                'is_default' => $default, 'sort' => $i,
            ]);
            if ($plan->wasRecentlyCreated) {
                foreach ($ent as $k => $v) {
                    $plan->entitlements()->create(['key' => $k, 'value' => $v]);
                }
            } else {
                $plan->entitlements()->firstOrCreate(['key' => 'telegram_mini_app'], ['value' => $ent['telegram_mini_app']]);
            }
        }

        $blocks = [
            ['home', 'hero', 'Run your whole business in one place.', 'គ្រប់គ្រងអាជីវកម្មទាំងមូល នៅកន្លែងតែមួយ។',
                'Sales, stock, QR ordering, customer debts and profit — connected, in Khmer and English, with an assistant that answers from your real numbers.',
                'ការលក់ ស្តុក ការកុម្ម៉ង់ QR បំណុលអតិថិជន និងចំណេញ — ភ្ជាប់គ្នា ជាភាសាខ្មែរ និងអង់គ្លេស ជាមួយជំនួយការដែលឆ្លើយពីលេខពិតរបស់អ្នក។'],
            ['faq', 'faq_1', 'Do my customers need to install an app?', 'តើអតិថិជនត្រូវដំឡើងកម្មវិធីទេ?',
                'No. Customers scan the QR code on their table or open your store link in any phone browser.', 'ទេ។ អតិថិជនស្កេន QR នៅលើតុ ឬបើកតំណហាងរបស់អ្នកក្នុងកម្មវិធីរុករកទូរស័ព្ទណាមួយ។'],
            ['faq', 'faq_2', 'Can I use dollars and riel?', 'តើខ្ញុំអាចប្រើដុល្លារ និងរៀលបានទេ?',
                'Yes. Choose your main currency, set your own exchange rate, and accept payments in either. Each payment keeps the rate it used.', 'បាន។ ជ្រើសរូបិយប័ណ្ណចម្បង កំណត់អត្រាប្តូរប្រាក់ផ្ទាល់ខ្លួន ហើយទទួលការបង់ប្រាក់ជាដុល្លារ ឬរៀល។'],
            ['faq', 'faq_3', 'Is my data private?', 'តើទិន្នន័យរបស់ខ្ញុំឯកជនទេ?',
                'Yes. Each business is isolated. KBI staff cannot see your sales or finances unless you grant time-limited access from Settings.', 'បាទ/ចាស។ អាជីវកម្មនីមួយៗដាច់ដោយឡែក។ បុគ្គលិក KBI មិនអាចមើលការលក់ ឬហិរញ្ញវត្ថុរបស់អ្នកបានទេ លុះត្រាតែអ្នកអនុញ្ញាត។'],
            ['faq', 'faq_4', 'What happens if my plan ends?', 'បើគម្រោងរបស់ខ្ញុំផុតកំណត់ តើមានអ្វីកើតឡើង?',
                'Nothing is deleted. You move to the free plan limits and can always view and export your records.', 'គ្មានអ្វីត្រូវបានលុបទេ។ អ្នកប្តូរទៅដែនកំណត់គម្រោងឥតគិតថ្លៃ ហើយអាចមើល និងនាំចេញកំណត់ត្រាបានជានិច្ច។'],
            ['faq', 'faq_5', 'Does the AI make up numbers?', 'តើ AI បង្កើតលេខដោយខ្លួនឯងទេ?',
                'No. The assistant can only read your recorded data through fixed tools. If something has not been recorded, it says so.', 'ទេ។ ជំនួយការអាចអានតែទិន្នន័យដែលបានកត់ត្រា។ បើមិនទាន់មានទិន្នន័យ វានឹងប្រាប់អ្នក។'],
            ['about', 'mission', 'Better decisions for every Cambodian business.', 'ការសម្រេចចិត្តល្អជាងមុន សម្រាប់អាជីវកម្មកម្ពុជាគ្រប់រូប។', null, null],
        ];
        foreach ($blocks as $i => [$page, $key, $ten, $tkm, $ben, $bkm]) {
            CmsBlock::query()->firstOrCreate(['page' => $page, 'key' => $key],
                ['title_en' => $ten, 'title_km' => $tkm, 'body_en' => $ben, 'body_km' => $bkm, 'sort' => $i, 'is_published' => true]);
        }
    }
}
