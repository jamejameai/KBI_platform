import '../core/constants/developer_profile.dart';
import '../core/i18n/strings.dart';
import '../core/money.dart';
import '../data/models.dart';
import 'insights.dart';
import 'record_parser.dart';

/// A reply from the assistant. When [entries] is not empty the owner told us
/// a sale/expense and the UI offers a "Save" button.
class AssistantReply {
  const AssistantReply(this.text, {this.entries = const []});
  final String text;
  final List<ParsedEntry> entries;
}

/// Answers questions using ONLY the owner's real records — it never makes
/// numbers up. Works offline in Khmer and English. Replies in the language
/// of the question.
///
/// Built so it can later be swapped for (or combined with) a cloud LLM: the
/// same facts computed here can be passed to the model as context.
class Assistant {
  Assistant._();

  static final _khmerScript = RegExp('[ក-៿]');

  static AssistantReply answer(
    String question, {
    required List<Txn> txns,
    required List<Product> products,
    required List<Customer> customers,
    required List<Supplier> suppliers,
    required DateTime now,
  }) {
    final km = _khmerScript.hasMatch(question);
    final s = S(km);
    String t(String k, String e) => km ? k : e;
    final q = Money.toLatinDigits(question).toLowerCase().trim();
    bool has(List<String> words) => words.any(q.contains);
    bool hasWord(List<String> words) =>
        words.any((w) => RegExp('\\b${RegExp.escape(w)}\\b').hasMatch(q));

    if (q.isEmpty) return AssistantReply(_help(km));

    // 1. The owner is telling us a sale/expense, not asking.
    // Specific question phrases only: 'ណា' alone also appears in 'ណាស់'.
    final isQuestion = q.contains('?') ||
        q.contains('？') ||
        q.endsWith('ទេ') ||
        has(['តើ', 'ប៉ុន្មាន', 'អ្វី', 'អ្នកណា', 'មួយណា', 'ណាខ្លះ',
            'យ៉ាងម៉េច', 'យ៉ាងដូចម្តេច', 'ឬទេ']) ||
        hasWord(['how', 'what', 'who', 'which', 'when', 'did', 'do', 'is', 'are']);
    final entries = RecordParser.parse(question);
    if (entries.isNotEmpty && !isQuestion) {
      final lines = entries
          .map((e) =>
              '• ${s.typeLabel(e.type)}: ${e.currency == Currency.usd ? Money.usd(e.originalMinor) : Money.khr(e.originalMinor)}')
          .join('\n');
      return AssistantReply(
        t('ខ្ញុំយល់ថា៖\n$lines\nចុច «រក្សាទុក» ដើម្បីកត់ត្រា។',
            'I understood:\n$lines\nTap “Save” to record it.'),
        entries: entries,
      );
    }

    // 2. Which period?
    final (period, periodLabel) = _period(q, now, km);

    // 3. Which topic? Order matters ("លក់ដាច់" contains "លក់").
    if (has(['ដាច់', 'ពេញនិយម']) ||
        hasWord(['best', 'top', 'popular', 'bestseller', 'most'])) {
      final top = Insights.topProducts(txns, products, period);
      if (top.isEmpty) {
        return AssistantReply(t(
            '$periodLabel មិនទាន់មានការលក់ពីស្តុកទេ។ លក់តាមផ្ទាំង «ស្តុក» ដើម្បីដឹងថាទំនិញអ្វីលក់ដាច់។',
            'No stock sales $periodLabel yet. Sell from the Stock tab to see your best sellers.'));
      }
      final lines = top.take(3).toList().asMap().entries.map((e) {
        final r = e.value;
        return '${e.key + 1}. ${r.product.name} — ${r.quantity} ${r.product.unit} (${Money.usd(r.salesCents)})';
      }).join('\n');
      return AssistantReply(t('ទំនិញលក់ដាច់ជាងគេ $periodLabel៖\n$lines',
          'Best sellers $periodLabel:\n$lines'));
    }

    if (has(['ជំពាក់', 'បំណុល', 'ខ្ចី']) ||
        hasWord(['owe', 'owes', 'debt', 'debts', 'credit'])) {
      final debtors = Insights.debtors(customers);
      if (debtors.isEmpty) {
        return AssistantReply(
            t('គ្មានអតិថិជនណាជំពាក់អ្នកទេ។', 'Nobody owes you money right now.'));
      }
      final lines = debtors
          .take(5)
          .map((c) => '• ${c.name}: ${Money.usd(c.balanceCents)}')
          .join('\n');
      final extra = debtors.length > 5
          ? t('\n… និង ${debtors.length - 5} នាក់ទៀត',
              '\n… and ${debtors.length - 5} more')
          : '';
      return AssistantReply(t(
          'អតិថិជន ${debtors.length} នាក់ជំពាក់អ្នកសរុប ${Money.usd(Insights.totalOwed(customers))}៖\n$lines$extra',
          '${debtors.length} customer${debtors.length == 1 ? '' : 's'} owe you ${Money.usd(Insights.totalOwed(customers))}:\n$lines$extra'));
    }

    if (has(['ចំណេញ', 'ចំនេញ', 'ខាត']) ||
        hasWord(['profit', 'profits', 'loss', 'earn', 'earned', 'net'])) {
      final sum = Insights.summarize(txns, period);
      if (sum.isEmpty) return AssistantReply(_noRecords(periodLabel, km));
      final p = sum.profitCents;
      final head = p >= 0
          ? t('$periodLabel អ្នកចំណេញ ${Money.usd(p)}។',
              'Your profit $periodLabel is ${Money.usd(p)}.')
          : t('$periodLabel អ្នកខាត ${Money.usd(-p)}។',
              'You made a loss of ${Money.usd(-p)} $periodLabel.');
      return AssistantReply('$head\n'
          '• ${s.sales}: ${Money.usd(sum.salesCents)}\n'
          '• ${s.expenses}: ${Money.usd(sum.expenseCents)}');
    }

    if (has(['ចំណាយ']) ||
        hasWord(['expense', 'expenses', 'spent', 'spend', 'cost', 'costs'])) {
      final sum = Insights.summarize(txns, period);
      final list = txns
          .where((x) => !x.isSale && period.contains(x.date))
          .toList()
        ..sort((a, b) => b.amountCents.compareTo(a.amountCents));
      if (list.isEmpty) {
        return AssistantReply(t('$periodLabel មិនមានចំណាយទេ។',
            'No expenses $periodLabel.'));
      }
      final biggest = list.first;
      final what = biggest.note.isEmpty ? '' : ' (${biggest.note})';
      return AssistantReply(t(
          '$periodLabel អ្នកចំណាយ ${Money.usd(sum.expenseCents)} (${list.length} ដង)។\nចំណាយធំជាងគេ៖ ${Money.usd(biggest.amountCents)}$what',
          'You spent ${Money.usd(sum.expenseCents)} $periodLabel (${list.length} expense${list.length == 1 ? '' : 's'}).\nBiggest: ${Money.usd(biggest.amountCents)}$what'));
    }

    if (has(['លក់', 'ចំណូល']) ||
        hasWord(['sale', 'sales', 'sell', 'sold', 'revenue', 'income'])) {
      final sum = Insights.summarize(txns, period);
      final n = txns.where((x) => x.isSale && period.contains(x.date)).length;
      if (n == 0) {
        return AssistantReply(t('$periodLabel មិនទាន់មានការលក់ទេ។',
            'No sales recorded $periodLabel yet.'));
      }
      return AssistantReply(t(
          '$periodLabel អ្នកលក់បាន ${Money.usd(sum.salesCents)} ($n កំណត់ត្រា)។',
          'You sold ${Money.usd(sum.salesCents)} $periodLabel ($n record${n == 1 ? '' : 's'}).'));
    }

    if (has(['ស្តុក', 'ស្ដុក', 'ជិតអស់', 'អស់ស្តុក']) ||
        hasWord(['stock', 'inventory', 'low']) ||
        q.contains('run out') ||
        q.contains('running out')) {
      if (products.isEmpty) {
        return AssistantReply(t('អ្នកមិនទាន់មានទំនិញក្នុងស្តុកទេ។ បន្ថែមវានៅផ្ទាំង «ស្តុក»។',
            'You have no products yet. Add them in the Stock tab.'));
      }
      final low = Insights.lowStock(products);
      if (low.isEmpty) {
        return AssistantReply(t('ទំនិញទាំងអស់ ${products.length} មុខ មានស្តុកគ្រប់គ្រាន់។',
            'All ${products.length} products have enough stock.'));
      }
      final lines =
          low.map((p) => '• ${p.name}: ${p.stock} ${p.unit}').join('\n');
      return AssistantReply(t('ទំនិញជិតអស់ស្តុក៖\n$lines\nគួរបញ្ជាទិញបន្ថែម។',
          'Low on stock:\n$lines\nTime to reorder.'));
    }

    if (has(['ផ្គត់ផ្គង់']) || hasWord(['supplier', 'suppliers', 'vendor'])) {
      if (suppliers.isEmpty) {
        return AssistantReply(t('អ្នកមិនទាន់មានអ្នកផ្គត់ផ្គង់ទេ។',
            'You have no suppliers saved yet.'));
      }
      final lines = suppliers.map((x) {
        final ph = x.phone.isEmpty ? '' : ' · ${x.phone}';
        final what = x.supplies.isEmpty ? '' : ' — ${x.supplies}';
        return '• ${x.name}$ph$what';
      }).join('\n');
      return AssistantReply(lines);
    }

    if (has(['ណែនាំ', 'គួរ', 'យោបល់', 'ជួយ']) ||
        hasWord(['advice', 'recommend', 'recommendation', 'tip', 'tips',
            'suggest', 'improve', 'help'])) {
      final tips = Insights.tips(
          txns: txns, products: products, customers: customers, now: now);
      final lines = tips.take(3).map((x) => '• ${s.tipText(x)}').join('\n');
      return AssistantReply(
          t('ការណែនាំសម្រាប់អ្នក៖\n$lines', 'My advice for you:\n$lines'));
    }

    if (has(['របាយការណ៍', 'សង្ខេប', 'ស្ថានភាព']) ||
        hasWord(['report', 'summary', 'overview', 'status'])) {
      final d = Insights.summarize(txns, Period.day(now));
      final m = Insights.summarize(txns, Period.month(now));
      return AssistantReply(t(
          'ថ្ងៃនេះ៖ លក់ ${Money.usd(d.salesCents)} · ចំណាយ ${Money.usd(d.expenseCents)} · ចំណេញ ${Money.usd(d.profitCents)}\n'
              'ខែនេះ៖ លក់ ${Money.usd(m.salesCents)} · ចំណាយ ${Money.usd(m.expenseCents)} · ចំណេញ ${Money.usd(m.profitCents)}\n'
              'អតិថិជនជំពាក់៖ ${Money.usd(Insights.totalOwed(customers))}',
          'Today: sales ${Money.usd(d.salesCents)} · expenses ${Money.usd(d.expenseCents)} · profit ${Money.usd(d.profitCents)}\n'
              'This month: sales ${Money.usd(m.salesCents)} · expenses ${Money.usd(m.expenseCents)} · profit ${Money.usd(m.profitCents)}\n'
              'Customers owe you: ${Money.usd(Insights.totalOwed(customers))}'));
    }

    // Developer Profile & Creator Background
    if (has(['អ្នកណាបង្កើត', 'នរណាបង្កើត', 'អ្នកបង្កើត', 'អ្នកអភិវឌ្ឍ', 'អ្នកឌីវ៉េឡុប', 'ឈឿន តិកឆាស', 'តិកឆាស']) ||
        q.contains('who made') ||
        q.contains('who built') ||
        q.contains('who developed') ||
        q.contains('who created') ||
        hasWord(['developer', 'creator', 'author', 'engineer', 'engineering', 'choeurn', 'tekchas', 'jj'])) {
      return AssistantReply(t(
        'កម្មវិធី Kampuchea Business Intelligence (KBI) នេះ ត្រូវបានបង្កើត និងអភិវឌ្ឍឡើងដោយផ្ទាល់ដោយលោក ឈឿន តិកឆាស (${DeveloperProfile.displayName}) '
            'ដែលជា${DeveloperProfile.khmerRole}។\n\n'
            'លោកបានរចនា និងសរសេរកូដប្រព័ន្ធទាំងមូល រួមមានកម្មវិធីទូរស័ព្ទ Flutter, ប្រព័ន្ធទិន្នន័យ MySQL & Supabase, '
            'និងបច្ចេកវិទ្យា AI ឆ្លាតវៃ (ProductMatteNet) សម្រាប់ម្ចាស់អាជីវកម្ម។',
        'This Kampuchea Business Intelligence app was engineered and created by ${DeveloperProfile.displayName}, '
            'a professional ${DeveloperProfile.role}.\n\n'
            'He built the entire super-app platform: the Flutter mobile app, high-performance MySQL & Supabase backends, '
            'and the PyTorch AI Studio (ProductMatteNet) for smart retail and business operations.',
      ));
    }

    if (has(['សួស្តី', 'ជំរាបសួរ']) || hasWord(['hello', 'hi', 'hey'])) {
      return AssistantReply(s.assistantHello);
    }

    // The owner said an amount but phrased it like a question.
    if (entries.isNotEmpty) {
      return AssistantReply(
        t('តើអ្នកចង់កត់ត្រាទេ?', 'Do you want to record this?'),
        entries: entries,
      );
    }
    return AssistantReply(_help(km));
  }

  static (Period, String) _period(String q, DateTime now, bool km) {
    String t(String k, String e) => km ? k : e;
    bool w(String word) => RegExp('\\b$word\\b').hasMatch(q);
    if (q.contains('ម្សិលមិញ') || w('yesterday')) {
      final y = DateTime(now.year, now.month, now.day - 1);
      return (Period.day(y), t('ម្សិលមិញ', 'yesterday'));
    }
    if (q.contains('ថ្ងៃនេះ') || w('today')) {
      return (Period.day(now), t('ថ្ងៃនេះ', 'today'));
    }
    if (q.contains('សប្តាហ៍') ||
        q.contains('សប្ដាហ៍') ||
        q.contains('អាទិត្យនេះ') ||
        w('week')) {
      return (Period.week(now), t('សប្តាហ៍នេះ', 'this week'));
    }
    if (q.contains('ខែមុន') || q.contains('last month')) {
      return (Period.previousMonth(now), t('ខែមុន', 'last month'));
    }
    if (q.contains('ឆ្នាំ') || w('year')) {
      return (Period.year(now), t('ឆ្នាំនេះ', 'this year'));
    }
    return (Period.month(now), t('ខែនេះ', 'this month'));
  }

  static String _noRecords(String periodLabel, bool km) => km
      ? '$periodLabel មិនទាន់មានកំណត់ត្រាទេ។ ចុច «កត់ត្រា» ដើម្បីចាប់ផ្តើម។'
      : 'No records $periodLabel yet. Tap “Record” to start.';

  static String _help(bool km) => km
      ? 'ខ្ញុំអាចឆ្លើយអំពី ចំណេញ ការលក់ ចំណាយ ទំនិញលក់ដាច់ ស្តុក បំណុល និងផ្តល់ការណែនាំ។\nឧ. «ខែនេះខ្ញុំចំណេញប៉ុន្មាន?»'
      : 'I can answer about profit, sales, expenses, best sellers, stock and debts, and give advice.\nTry: “How much profit this month?”';
}
