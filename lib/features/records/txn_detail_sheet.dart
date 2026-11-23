import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../core/services/receipts.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';

/// Shows one record with its receipt photo and a delete button.
Future<void> showTxnDetail(BuildContext context, Txn txn) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _TxnDetail(txn: txn),
  );
}

class _TxnDetail extends StatelessWidget {
  const _TxnDetail({required this.txn});
  final Txn txn;

  Future<void> _delete(BuildContext context) async {
    final s = context.sRead;
    final store = context.storeRead;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final ok = await confirmAction(
      context,
      title: s.deleteRecord,
      body: '${s.cannotUndo}\n\n${s.stockRestoredNote}',
      confirmLabel: s.delete,
    );
    if (!ok) return;
    final removed = store.deleteTxn(txn.id);
    await Receipts.delete(removed?.receiptFile);
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: KbiSnackContent(s.deleted)));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final store = context.store;
    final color = moneyColor(txn.type);
    final product = store.productById(txn.productId);
    final receipt = Receipts.file(txn.receiptFile);

    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 120,
                child: Text(
                  label,
                  style: tt.bodyMedium?.copyWith(color: AngkorTheme.dark),
                ),
              ),
              Expanded(child: Text(value, style: tt.titleMedium)),
            ],
          ),
        );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.recordDetails, style: tt.headlineMedium),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(
                txn.isSale
                    ? LucideIcons.arrowDownLeft
                    : LucideIcons.arrowUpRight,
                size: 20,
                color: AngkorTheme.dark,
              ),
              const SizedBox(width: 8),
              Text(s.typeLabel(txn.type), style: tt.titleLarge),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${txn.isSale ? '+' : '−'}${Money.usd(txn.amountCents)}',
            style: tt.displayMedium?.copyWith(color: color),
          ),
          const Divider(height: 32),
          row(s.date, '${s.fullDate(txn.date)} · ${s.time(txn.date)}'),
          if (txn.currency == Currency.khr)
            row(s.enteredAs, Money.original(txn)),
          if (txn.note.isNotEmpty) row(s.note, txn.note),
          if (txn.items.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              s.soldItems,
              style: tt.bodyMedium?.copyWith(color: AngkorTheme.dark),
            ),
            const SizedBox(height: 6),
            for (final item in txn.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item.name} × ${item.quantity} ${item.unit}',
                        style: tt.titleMedium,
                      ),
                    ),
                    Text(Money.usd(item.totalCents), style: tt.titleSmall),
                  ],
                ),
              ),
          ] else if (product != null && txn.quantity != null)
            row(
              s.navStock,
              '${product.name} × ${txn.quantity} ${product.unit}',
            ),
          if (receipt != null) ...[
            const SizedBox(height: 8),
            Text(s.receipt, style: tt.titleMedium),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(AngkorTheme.radiusMedium),
              child: Image.file(
                receipt,
                fit: BoxFit.contain,
                semanticLabel: s.receipt,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ],
          const SizedBox(height: 24),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AngkorTheme.error,
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () => _delete(context),
            icon: const Icon(LucideIcons.trash2, size: 20),
            label: Text(s.deleteRecord),
          ),
        ],
      ),
    );
  }
}
