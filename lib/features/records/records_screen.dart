import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../logic/insights.dart';
import '../record/record_sheet.dart';
import 'txn_detail_sheet.dart';

enum _Filter { all, sales, expenses }

/// All sales and expenses for a month, grouped by day, with a P&L summary.
class RecordsScreen extends StatefulWidget {
  const RecordsScreen({super.key});

  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  DateTime? _month; // first day of the shown month
  _Filter _filter = _Filter.all;

  bool _matches(Txn t) => switch (_filter) {
        _Filter.all => true,
        _Filter.sales => t.isSale,
        _Filter.expenses => !t.isSale,
      };

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final now = store.now();
    final month = _month ?? DateTime(now.year, now.month);
    final period = Period.month(month);
    final isCurrent = month.year == now.year && month.month == now.month;
    final summary = Insights.summarize(store.txns, period);

    final groups = <DateTime, List<Txn>>{};
    for (final t in store.txns) {
      if (!period.contains(t.date) || !_matches(t)) continue;
      groups.putIfAbsent(Period.dayStart(t.date), () => []).add(t);
    }

    return LargeTitleScaffold(
      title: s.navRecords,
      bottomPadding: 112,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'record-records',
        onPressed: () => showRecordSheet(context),
        icon: const Icon(LucideIcons.plus, size: 20),
        label: Text(s.record),
      ),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: s.previousMonth,
              icon: const Icon(LucideIcons.chevronLeft, size: 20),
              onPressed: () => setState(
                () => _month = DateTime(month.year, month.month - 1),
              ),
            ),
            Expanded(
              child: Text(
                s.monthYear(month),
                textAlign: TextAlign.center,
                style: tt.titleLarge,
              ),
            ),
            IconButton(
              tooltip: s.nextMonth,
              icon: const Icon(LucideIcons.chevronRight, size: 20),
              onPressed: isCurrent
                  ? null
                  : () => setState(
                        () => _month = DateTime(month.year, month.month + 1),
                      ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        StatsCard(
          stats: [
            StatTile(
              label: s.sales,
              value: Money.usdShort(summary.salesCents),
              valueColor: AngkorTheme.success,
            ),
            StatTile(
              label: s.expenses,
              value: Money.usdShort(summary.expenseCents),
            ),
            StatTile(
              label: summary.profitCents >= 0 ? s.profit : s.loss,
              value: Money.usdShort(summary.profitCents),
              valueColor: summary.profitCents > 0
                  ? AngkorTheme.success
                  : (summary.profitCents < 0
                      ? AngkorTheme.error
                      : AngkorTheme.dark),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AppSegmented<_Filter>(
          segments: {
            _Filter.all: s.all,
            _Filter.sales: s.sales,
            _Filter.expenses: s.expenses,
          },
          selected: _filter,
          onChanged: (v) => setState(() => _filter = v),
        ),
        if (groups.isEmpty)
          EmptyState(
            icon: LucideIcons.receiptText,
            title: s.noRecords,
            body: s.emptyHomeBody,
          ),
        for (final entry in groups.entries) ...[
          const SizedBox(height: 20),
          _DayHeader(day: entry.key, txns: entry.value, now: now),
          GroupSection(
            dividerIndent: 50,
            children: [
              for (final t in entry.value)
                TxnTile(txn: t, onTap: () => showTxnDetail(context, t)),
            ],
          ),
        ],
      ],
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.day, required this.txns, required this.now});
  final DateTime day;
  final List<Txn> txns;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    var net = 0;
    for (final t in txns) {
      net += t.isSale ? t.amountCents : -t.amountCents;
    }
    final text = net >= 0 ? '+${Money.usd(net)}' : '−${Money.usd(-net)}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Semantics(
        header: true,
        child: Row(
          children: [
            Expanded(child: Text(s.dayLabel(day, now), style: tt.bodySmall)),
            Text(text, style: tt.bodySmall),
          ],
        ),
      ),
    );
  }
}
