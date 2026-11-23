import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../menu/menu_models.dart';
import '../../menu/menu_strings.dart';
import 'menu_widgets.dart';
import 'orders_tab.dart';

/// Kitchen Display: big tickets for accepted orders, oldest first, with only
/// the two buttons the kitchen needs. No prices or money.
class KitchenScreen extends StatefulWidget {
  const KitchenScreen({super.key});

  @override
  State<KitchenScreen> createState() => _KitchenScreenState();
}

class _KitchenScreenState extends State<KitchenScreen> {
  Timer? _tick;
  bool _showReady = false;
  Set<String> _seen = {};
  bool _first = true;

  static const _cooking = {OrderStatus.accepted, OrderStatus.preparing};

  @override
  void initState() {
    super.initState();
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

  /// Sound + vibration when a ticket arrives that the kitchen has not seen.
  void _alertOnNew(List<MenuOrder> tickets) {
    final ids = tickets.map((o) => o.id).toSet();
    if (!_first && ids.difference(_seen).isNotEmpty) {
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.heavyImpact();
    }
    _first = false;
    _seen = ids;
  }

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final store = context.menu;
    final now = store.now();
    final cooking =
        store.openOrders.where((o) => _cooking.contains(o.status)).toList();
    final ready = _showReady
        ? store.openOrders.where((o) => o.status == OrderStatus.ready).toList()
        : const <MenuOrder>[];
    _alertOnNew(cooking);
    final tickets = [...cooking, ...ready];

    return Scaffold(
      appBar: AppBar(
        title: Text('${ms.kitchen} (${cooking.length})'),
        actions: [
          Row(children: [
            Text(ms.showReady),
            Switch(
                value: _showReady,
                onChanged: (v) => setState(() => _showReady = v)),
            const SizedBox(width: 8),
          ]),
        ],
      ),
      body: tickets.isEmpty
          ? Center(
              child: EmptyState(
                icon: LucideIcons.chefHat,
                title: ms.kitchenEmpty,
                body: ms.kitchenEmptyBody,
              ),
            )
          : LayoutBuilder(builder: (context, c) {
              final cols = (c.maxWidth / 360).floor().clamp(1, 4);
              final width = (c.maxWidth - 16 * (cols + 1)) / cols;
              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    for (final o in tickets)
                      SizedBox(
                          width: width, child: _Ticket(order: o, now: now)),
                  ],
                ),
              );
            }),
    );
  }
}

class _Ticket extends StatefulWidget {
  const _Ticket({required this.order, required this.now});
  final MenuOrder order;
  final DateTime now;

  @override
  State<_Ticket> createState() => _TicketState();
}

class _TicketState extends State<_Ticket> {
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
    // Age since the kitchen got it (accepted), not since the customer ordered.
    final accepted = order.history
            .where((h) => h.status == OrderStatus.accepted)
            .firstOrNull
            ?.at ??
        order.createdAt;
    final age = minutesSince(accepted, widget.now);
    final next = switch (order.status) {
      OrderStatus.accepted => OrderStatus.preparing,
      OrderStatus.preparing => OrderStatus.ready,
      _ => null,
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Text(order.ticket,
                style:
                    tt.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
            const Spacer(),
            StatusTag(order.status),
          ]),
          Text(orderPlace(ms, order), style: tt.titleLarge),
          Text(
            '${ms.source(order.source)} · ${ms.minutesAgo(age)}',
            style: tt.titleSmall?.copyWith(
              color: age >= 10 ? AngkorTheme.dark : AngkorTheme.textSecondary,
              fontWeight: age >= 10 ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          const Divider(height: 20),
          OrderLinesView(order: order, large: true, showPrices: false),
          if (next != null) ...[
            const SizedBox(height: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              onPressed: _busy ? null : () => _advance(next),
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AngkorTheme.white,
                      ),
                    )
                  : Text(ms.action(next)),
            ),
          ],
        ],
      ),
    );
  }
}
