import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../core/services/kbi_order_bridge.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../menu/business_ledger.dart';
import '../../menu/menu_models.dart';
import '../../menu/menu_strings.dart';
import '../../menu/order_engine.dart';
import '../../menu/remote/menu_remote.dart';
import 'menu_widgets.dart';

/// Live order queue, oldest first, grouped by what staff must do next.
class OrdersTab extends StatefulWidget {
  const OrdersTab({super.key, required this.onNewOrder});
  final VoidCallback onNewOrder;

  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Refresh "x min ago" labels.
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      _tick = Timer.periodic(
          const Duration(seconds: 30), (_) => mounted ? setState(() {}) : null);
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final store = context.menu;
    final sync = context.sync;
    final open = store.openOrders;
    final now = store.now();
    final finishedToday = store.closedOrders
        .where((o) =>
            o.updatedAt.year == now.year &&
            o.updatedAt.month == now.month &&
            o.updatedAt.day == now.day)
        .toList();

    List<MenuOrder> by(Set<OrderStatus> s) =>
        open.where((o) => s.contains(o.status)).toList();
    final groups = [
      (ms.groupNew, by({OrderStatus.newOrder})),
      (ms.groupKitchen, by({OrderStatus.accepted, OrderStatus.preparing})),
      (ms.groupReady, by({OrderStatus.ready})),
      (ms.groupServed, by({OrderStatus.served})),
    ];

    final syncErrorLine = sync?.lastError == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                const Icon(LucideIcons.cloudOff,
                    size: 16, color: AngkorTheme.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    sync!.lastError!.code == 'auth'
                        ? ms.authError
                        : ms.cantReachOnline,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          );

    final alertOrder = sync?.activeNewOrderAlert;
    final incomingBanner = alertOrder == null
        ? null
        : _IncomingOrderBanner(order: alertOrder);

    if (open.isEmpty && finishedToday.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?syncErrorLine,
          ?incomingBanner,
          EmptyState(
            icon: LucideIcons.receiptText,
            title: ms.noOrdersTitle,
            body: ms.noOrdersBody,
            actionLabel: ms.newOrder,
            onAction: widget.onNewOrder,
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?syncErrorLine,
        ?incomingBanner,
        if (open.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Text(ms.noOrdersTitle,
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center),
          ),
        for (final (title, orders) in groups)
          if (orders.isNotEmpty) ...[
            SectionTitle('$title (${orders.length})'),
            for (final o in orders)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OrderCard(order: o, now: now),
              ),
          ],
        if (finishedToday.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('${ms.finishedToday} (${finishedToday.length})',
                    style: Theme.of(context).textTheme.headlineSmall),
                children: [
                  for (final o in finishedToday)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: OrderCard(order: o, now: now),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class OrderCard extends StatefulWidget {
  const OrderCard({super.key, required this.order, required this.now});
  final MenuOrder order;
  final DateTime now;

  @override
  State<OrderCard> createState() => _OrderCardState();
}

class _OrderCardState extends State<OrderCard> {
  bool _busy = false;

  Future<void> _advance(OrderStatus next) {
    if (_busy) return Future.value();
    return advanceOrder(
      context,
      widget.order,
      next,
      onBusyChanged: (b) {
        if (mounted) setState(() => _busy = b);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final tt = Theme.of(context).textTheme;
    final order = widget.order;
    final next = OrderEngine.primaryNext(order.status, order.fulfillment);
    final summary = order.lines
        .map((l) => '${l.quantity}× ${ms.name(l.name)}')
        .join(', ');

    return AppCard(
      onTap: () => showMenuSheet(context, OrderDetailSheet(orderId: order.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Text(order.ticket,
                style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(orderPlace(ms, order),
                  style: tt.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
            StatusTag(order.status),
          ]),
          if (order.customerPhone.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(order.customerPhone, style: tt.bodySmall),
          ],
          const SizedBox(height: 4),
          Text(summary,
              style: tt.bodyMedium,
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
          if (order.note.isNotEmpty ||
              order.lines.any((l) => l.note.isNotEmpty))
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(children: [
                const Icon(LucideIcons.stickyNote,
                    size: 15, color: AngkorTheme.textSecondary),
                const SizedBox(width: 4),
                Text(ms.specialInstructions, style: tt.bodySmall),
              ]),
            ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: Text(
                '${ms.source(order.source)} · '
                '${ms.minutesAgo(minutesSince(order.createdAt, widget.now))} · '
                '${Money.usd(order.totalCents)}',
                style: tt.bodySmall,
              ),
            ),
            if (next != null && order.isOpen)
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  minimumSize: const Size(0, 44),
                ),
                onPressed: _busy ? null : () => _advance(next),
                child: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AngkorTheme.white,
                        ),
                      )
                    : Text(ms.action(next)),
              ),
          ]),
        ],
      ),
    );
  }
}

/// Moves an order forward; completing it goes through payment.
Future<void> advanceOrder(
  BuildContext context,
  MenuOrder order,
  OrderStatus to, {
  ValueChanged<bool>? onBusyChanged,
}) async {
  if (to == OrderStatus.completed) {
    await takePayment(context, order, onBusyChanged: onBusyChanged);
    return;
  }
  final ms = context.msRead;
  final sync = context.syncRead;
  onBusyChanged?.call(true);
  try {
    if (KbiOrderBridge.isKbiOrder(order) && KbiOrderBridge.instance.isConnected) {
      await KbiOrderBridge.instance.updateOrderStatus(order, to);
    } else if (order.isRemote && sync != null) {
      await sync.setStatus(order, to);
    } else {
      context.menuRead.setStatus(order.id, to);
    }
  } on OrderException catch (e) {
    if (context.mounted) showSnack(context, ms.error(e));
  } on RemoteError catch (e) {
    if (context.mounted) showSnack(context, ms.remoteError(e));
  } on KbiBridgeException catch (e) {
    if (context.mounted) showSnack(context, e.message);
  } finally {
    onBusyChanged?.call(false);
  }
}

/// Asks how the customer paid, then records the sale and finishes the order.
Future<bool> takePayment(
  BuildContext context,
  MenuOrder order, {
  ValueChanged<bool>? onBusyChanged,
}) async {
  final ms = context.msRead;
  final method = await showDialog<PaymentMethod>(
    context: context,
    builder: (_) => _PaymentDialog(
        ms: ms, total: dualPrice(context, order.totalCents)),
  );
  if (method == null || !context.mounted) return false;

  final menu = context.menuRead;
  final sync = context.syncRead;
  final biz = context.storeRead;
  final ledger = BusinessStoreLedger(biz);
  final note = ms.saleNote(order.ticket, order.tableName);

  // Check stock before calling sync.complete so a shortfall confirmation
  // happens before touching the ledger or server.
  var allowShortfall = false;
  final shortfalls = menu.stockShortfalls(order, ledger);
  if (shortfalls.isNotEmpty) {
    final names = shortfalls
        .map((id) => biz.productById(id)?.name ?? id)
        .join(', ');
    final ok = await confirmAction(context,
        title: ms.notEnoughStockTitle,
        body: ms.notEnoughStockBody(names),
        confirmLabel: ms.recordAnyway,
        destructive: false);
    if (!ok || !context.mounted) return false;
    allowShortfall = true;
  }

  onBusyChanged?.call(true);
  try {
    if (order.isRemote && sync != null) {
      await sync.complete(order,
          ledger: ledger,
          method: method,
          saleNote: note,
          allowStockShortfall: allowShortfall);
    } else {
      menu.completeOrder(order.id,
          ledger: ledger,
          method: method,
          saleNote: note,
          allowStockShortfall: allowShortfall);
    }
  } on OrderException catch (e) {
    if (context.mounted) showSnack(context, ms.error(e));
    return false;
  } on RemoteError catch (e) {
    if (context.mounted) showSnack(context, ms.remoteError(e));
    return false;
  } catch (_) {
    // Ledger write failed; completeOrder already rolled back and the order
    // stays open, so staff can simply try again.
    if (context.mounted) showSnack(context, ms.paymentNotRecorded);
    return false;
  } finally {
    onBusyChanged?.call(false);
  }
  if (context.mounted) showSnack(context, ms.completedSale);
  return true;
}

class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog({required this.ms, required this.total});
  final MS ms;
  final String total;

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  PaymentMethod _method = PaymentMethod.cash;

  @override
  Widget build(BuildContext context) {
    final ms = widget.ms;
    final tt = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(ms.takePayment),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${ms.total}: ${widget.total}', style: tt.titleMedium),
          const SizedBox(height: 12),
          RadioGroup<PaymentMethod>(
            groupValue: _method,
            onChanged: (v) => setState(() => _method = v!),
            child: Column(children: [
              RadioListTile(
                contentPadding: EdgeInsets.zero,
                value: PaymentMethod.cash,
                title: Text(ms.cash),
              ),
              RadioListTile(
                contentPadding: EdgeInsets.zero,
                value: PaymentMethod.khqrCheckedByStaff,
                title: Text(ms.khqr),
              ),
            ]),
          ),
          if (_method == PaymentMethod.khqrCheckedByStaff)
            Text(ms.khqrHelp, style: tt.bodySmall),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.s.cancel)),
        TextButton(
            onPressed: () => Navigator.pop(context, _method),
            child: Text(ms.paymentReceived)),
      ],
    );
  }
}

/// Full order details with every allowed action.
class OrderDetailSheet extends StatefulWidget {
  const OrderDetailSheet({super.key, required this.orderId});
  final String orderId;

  @override
  State<OrderDetailSheet> createState() => _OrderDetailSheetState();
}

class _OrderDetailSheetState extends State<OrderDetailSheet> {
  bool _busy = false;

  Future<void> _advance(MenuOrder o, OrderStatus to) {
    if (_busy) return Future.value();
    return advanceOrder(
      context,
      o,
      to,
      onBusyChanged: (b) {
        if (mounted) setState(() => _busy = b);
      },
    );
  }

  Future<void> _stop(MenuOrder o, OrderStatus to) async {
    if (_busy) return;
    final ms = context.msRead;
    final ok = await confirmAction(context,
        title: to == OrderStatus.rejected ? ms.rejectQ : ms.cancelQ,
        body: ms.noSaleRecorded,
        confirmLabel: ms.action(to));
    if (ok && context.mounted) await _advance(o, to);
  }

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final store = context.menu;
    final o = store.orderById(widget.orderId);
    if (o == null) return const SizedBox.shrink();
    final next = OrderEngine.primaryNext(o.status, o.fulfillment);
    bool can(OrderStatus to) =>
        OrderEngine.canTransition(o.status, to, fulfillment: o.fulfillment);

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Row(children: [
          Text(o.ticket,
              style: tt.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(width: 12),
          Expanded(child: Text(orderPlace(ms, o), style: tt.titleMedium)),
          StatusTag(o.status),
        ]),
        Text(
          '${ms.source(o.source)} · ${s.time(o.createdAt)} · '
          '${ms.minutesAgo(minutesSince(o.createdAt, store.now()))}',
          style: tt.bodySmall,
        ),
        if (o.customerPhone.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text('${s.phone}: ${o.customerPhone}', style: tt.bodySmall),
        ],
        const Divider(height: 24),
        OrderLinesView(order: o),
        const Divider(height: 24),
        Row(children: [
          Expanded(child: Text(ms.total, style: tt.titleLarge)),
          Text(
            dualPrice(context, o.totalCents),
            style: tt.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: AngkorTheme.success,
            ),
          ),
        ]),
        if (o.paymentStatus == PaymentStatus.paid)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${ms.paid} · ${o.paymentMethod == PaymentMethod.cash ? ms.cash : ms.khqr}',
              style: tt.bodyMedium?.copyWith(color: AngkorTheme.success),
            ),
          ),
        const SizedBox(height: 16),
        if (next != null && o.isOpen)
          ElevatedButton(
            onPressed: _busy ? null : () => _advance(o, next),
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AngkorTheme.white,
                    ),
                  )
                : Text(ms.action(next)),
          ),
        if (o.isOpen &&
            next != OrderStatus.completed &&
            can(OrderStatus.completed)) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : () => _advance(o, OrderStatus.completed),
            child: Text(ms.action(OrderStatus.completed)),
          ),
        ],
        if (can(OrderStatus.rejected))
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AngkorTheme.error),
            onPressed: _busy ? null : () => _stop(o, OrderStatus.rejected),
            child: Text(ms.action(OrderStatus.rejected)),
          ),
        if (can(OrderStatus.cancelled) && o.status != OrderStatus.newOrder)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AngkorTheme.error),
            onPressed: _busy ? null : () => _stop(o, OrderStatus.cancelled),
            child: Text(ms.action(OrderStatus.cancelled)),
          ),
        SectionTitle(ms.history),
        for (final h in o.history.reversed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(children: [
              SizedBox(
                  width: 64, child: Text(s.time(h.at), style: tt.bodySmall)),
              Text(ms.status(h.status), style: tt.bodyMedium),
            ]),
          ),
      ],
    );
  }
}

class _IncomingOrderBanner extends StatelessWidget {
  const _IncomingOrderBanner({required this.order});
  final MenuOrder order;

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final sync = context.sync;
    final tt = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AngkorTheme.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () =>
              showMenuSheet(context, OrderDetailSheet(orderId: order.id)),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AngkorTheme.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AngkorTheme.lightGray,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(LucideIcons.zap,
                              size: 14, color: AngkorTheme.dark),
                          const SizedBox(width: 4),
                          Text(
                            order.source == OrderSource.telegram
                                ? ms.newTelegramOrderBanner
                                : order.source == OrderSource.tableQr
                                    ? ms.newQrOrderBanner
                                    : ms.newOnlineOrderBanner,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AngkorTheme.dark,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(LucideIcons.x,
                          size: 18, color: AngkorTheme.textSecondary),
                      onPressed: () => sync?.dismissNewOrderBanner(),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 28, minHeight: 28),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${order.ticket} · ${orderPlace(ms, order)}',
                            style: tt.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${order.lines.length} ${ms.tabOrders.toLowerCase()} · ${dualPrice(context, order.totalCents)}',
                            style: tt.bodySmall
                                ?.copyWith(color: AngkorTheme.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AngkorTheme.dark,
                        foregroundColor: AngkorTheme.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AngkorTheme.radiusSmall),
                        ),
                      ),
                      onPressed: () => sync?.acceptOrder(order.id),
                      icon: const Icon(LucideIcons.check, size: 16),
                      label: Text(ms.accept),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
