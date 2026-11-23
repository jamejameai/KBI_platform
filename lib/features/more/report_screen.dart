import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_scope.dart';
import '../../core/i18n/strings.dart';
import '../../core/money.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/store.dart';
import '../../logic/insights.dart';

/// Daily business report, shareable to Telegram.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  DateTime? _day;

  /// Plain-text report used for Telegram / copy.
  static String buildText(BusinessStore store, DateTime day, S s) {
    final sum = Insights.summarize(store.txns, Period.day(day));
    final top =
        Insights.topProducts(store.txns, store.products, Period.day(day));
    final low = Insights.lowStock(store.products);
    final owed = Insights.totalOwed(store.customers);
    final b = StringBuffer()
      ..writeln('📊 ${s.dailyReport} — ${store.settings.businessName}')
      ..writeln(s.fullDate(day))
      ..writeln()
      ..writeln('${s.sales}: ${Money.usd(sum.salesCents)}')
      ..writeln('${s.expenses}: ${Money.usd(sum.expenseCents)}')
      ..writeln(
        '${sum.profitCents >= 0 ? s.profit : s.loss}: ${Money.usd(sum.profitCents.abs())}',
      )
      ..writeln('${s.transactions}: ${sum.count}');
    if (top.isNotEmpty) {
      b
        ..writeln()
        ..writeln('${s.topProducts}:');
      for (final r in top.take(3)) {
        b.writeln('• ${r.product.name} × ${r.quantity}');
      }
    }
    if (low.isNotEmpty) {
      b
        ..writeln()
        ..writeln('${s.lowStockTitle}: ${low.map((p) => p.name).join(', ')}');
    }
    if (owed > 0) {
      b
        ..writeln()
        ..writeln('${s.totalOwed}: ${Money.usd(owed)}');
    }
    b
      ..writeln()
      ..write('— ${S.appName}');
    return b.toString();
  }

  Future<void> _share(String text) async {
    final s = context.sRead;
    final messenger = ScaffoldMessenger.of(context);
    final encoded = Uri.encodeComponent(text);
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse('tg://msg?text=$encoded'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!opened) {
      try {
        opened = await launchUrl(
          Uri.parse('https://t.me/share/url?url=%20&text=$encoded'),
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {}
    }
    if (!opened) {
      await Clipboard.setData(ClipboardData(text: text));
      messenger
          .showSnackBar(SnackBar(content: KbiSnackContent(s.telegramFailed)));
    }
  }

  Future<void> _copy(String text) async {
    final s = context.sRead;
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(SnackBar(content: KbiSnackContent(s.copied)));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final now = store.now();
    final day = _day ?? Period.dayStart(now);
    final isToday = Period.dayStart(now) == day;
    final period = Period.day(day);
    final sum = Insights.summarize(store.txns, period);
    final top = Insights.topProducts(store.txns, store.products, period);
    final low = Insights.lowStock(store.products);
    final debtors = Insights.debtors(store.customers);
    final text = buildText(store, day, s);

    Widget line(String a, String b, {Widget? lead, Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              if (lead != null) ...[lead, const SizedBox(width: 10)],
              Expanded(child: Text(a, style: tt.titleMedium)),
              Text(b, style: tt.titleMedium?.copyWith(color: color)),
            ],
          ),
        );

    return LargeTitleScaffold(
      title: s.dailyReport,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: s.previousDay,
              icon: const Icon(LucideIcons.chevronLeft, size: 20),
              onPressed: () => setState(
                () => _day = DateTime(day.year, day.month, day.day - 1),
              ),
            ),
            Expanded(
              child: Text(
                s.dayLabel(day, now),
                textAlign: TextAlign.center,
                style: tt.titleLarge,
              ),
            ),
            IconButton(
              tooltip: s.nextDay,
              icon: const Icon(LucideIcons.chevronRight, size: 20),
              onPressed: isToday
                  ? null
                  : () => setState(
                        () => _day = DateTime(day.year, day.month, day.day + 1),
                      ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        StatsCard(
          stats: [
            StatTile(
              label: s.sales,
              value: Money.usdShort(sum.salesCents),
              valueColor: AngkorTheme.success,
            ),
            StatTile(
              label: s.expenses,
              value: Money.usdShort(sum.expenseCents),
            ),
          ],
        ),
        const SizedBox(height: 8),
        StatsCard(
          stats: [
            StatTile(
              label: sum.profitCents >= 0 ? s.profit : s.loss,
              value: Money.usdShort(sum.profitCents),
              valueColor: sum.profitCents > 0
                  ? AngkorTheme.success
                  : (sum.profitCents < 0
                      ? AngkorTheme.error
                      : AngkorTheme.dark),
            ),
            StatTile(label: s.transactions, value: '${sum.count}'),
          ],
        ),
        if (top.isNotEmpty) ...[
          SectionTitle(s.topProducts),
          GroupSection(
            children: [
              for (final r in top.take(5))
                line(
                  r.product.name,
                  '${r.quantity} ${r.product.unit} · ${Money.usd(r.salesCents)}',
                  color: AngkorTheme.success,
                ),
            ],
          ),
        ],
        if (low.isNotEmpty) ...[
          SectionTitle(s.lowStockTitle),
          GroupSection(
            children: [
              for (final p in low)
                line(
                  p.name,
                  '${p.stock} ${p.unit}',
                  lead: Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AngkorTheme.warning,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (debtors.isNotEmpty) ...[
          SectionTitle(s.whoOwes),
          GroupSection(
            children: [
              for (final c in debtors.take(5))
                line(c.name, Money.usd(c.balanceCents)),
            ],
          ),
        ],
        const SizedBox(height: 28),
        ElevatedButton.icon(
          onPressed: () => _share(text),
          icon: const Icon(LucideIcons.send, size: 20),
          label: Text(s.shareTelegram),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _copy(text),
          icon: const Icon(LucideIcons.copy, size: 20),
          label: Text(s.copyText),
        ),
      ],
    );
  }
}
