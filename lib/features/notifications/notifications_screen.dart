import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app_scope.dart';
import '../../core/i18n/strings.dart';
import '../../core/money.dart';
import '../../core/services/order_alert_service.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../menu/menu_models.dart';
import '../../menu/menu_strings.dart';
import '../../menu/order_alerts.dart';
import '../menu/menu_widgets.dart';
import '../menu/orders_tab.dart';

/// Opens the inbox, with the menu store in scope so an order can be
/// accepted right from its notification.
Future<void> openNotifications(BuildContext context, OrderAlerts alerts) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MenuScope(
        store: alerts.menu,
        child: SyncScope(
          sync: null,
          child: NotificationsScreen(alerts: alerts),
        ),
      ),
    ),
  );
}

/// Customer orders, newest first: "New" until the owner has seen them.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.alerts});
  final OrderAlerts alerts;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final Set<String> _newIds = {
    for (final o in widget.alerts.items)
      if (widget.alerts.isUnread(o)) o.id,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.alerts.markAllRead();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return ListenableBuilder(
      listenable: widget.alerts,
      builder: (context, _) {
        final items = widget.alerts.items;
        for (final o in items) {
          if (widget.alerts.isUnread(o)) _newIds.add(o.id);
        }
        final fresh = items.where((o) => _newIds.contains(o.id)).toList();
        final earlier = items.where((o) => !_newIds.contains(o.id)).toList();
        return LargeTitleScaffold(
          title: s.notifications,
          children: [
            const _SoundCard(),
            const SizedBox(height: 20),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 40),
                child: EmptyState(
                  icon: LucideIcons.bell,
                  title: s.noNotifications,
                  body: s.noNotificationsBody,
                ),
              ),
            if (fresh.isNotEmpty) ...[
              _Header(s.newSection),
              GroupSection(
                dividerIndent: 50,
                children: [
                  for (final o in fresh) _AlertTile(order: o, fresh: true),
                ],
              ),
              const SizedBox(height: 20),
            ],
            if (earlier.isNotEmpty) ...[
              _Header(s.earlierSection),
              GroupSection(
                dividerIndent: 50,
                children: [for (final o in earlier) _AlertTile(order: o)],
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Sound on/off for new orders, with a button to hear the chime.
class _SoundCard extends StatelessWidget {
  const _SoundCard();

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final ring = OrderAlertService.instance;
    return ValueListenableBuilder<bool>(
      valueListenable: ring.soundOn,
      builder: (context, on, _) => AppCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Icon(
              on ? LucideIcons.volume2 : LucideIcons.volumeX,
              size: 20,
              color: AngkorTheme.dark,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.orderSound, style: tt.titleSmall),
                  Text(s.orderSoundHelp, style: tt.bodySmall),
                ],
              ),
            ),
            TextButton(
              onPressed: on ? ring.playChime : null,
              child: Text(s.testSound),
            ),
            Switch(value: on, onChanged: ring.setSoundOn),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        child: Text(
          text,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: AngkorTheme.dark,
              ),
        ),
      );
}

/// "2× Iced coffee, 1× Num pang" — short enough for one line.
String orderSummary(MS ms, MenuOrder o) =>
    o.lines.map((l) => '${l.quantity}× ${ms.name(l.name)}').join(', ');

class _AlertTile extends StatelessWidget {
  const _AlertTile({required this.order, this.fresh = false});
  final MenuOrder order;
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final tt = Theme.of(context).textTheme;
    final now = context.menu.now();
    final o = order;
    final isTable = o.source == OrderSource.tableQr;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => showMenuSheet(context, OrderDetailSheet(orderId: o.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Icon(
                isTable ? LucideIcons.utensils : LucideIcons.shoppingBag,
                size: 20,
                color: AngkorTheme.dark,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        S.fullAppName,
                        maxLines: 1,
                        style: tt.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AngkorTheme.dark,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${o.ticket} · ${orderPlace(ms, o)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tt.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w400,
                              color: AngkorTheme.dark,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          ms.minutesAgo(minutesSince(o.createdAt, now)),
                          style: tt.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      orderSummary(ms, o),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodySmall?.copyWith(
                        color: AngkorTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          Money.usd(o.totalCents),
                          style: tt.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AngkorTheme.success,
                          ),
                        ),
                        const Spacer(),
                        StatusTag(o.status),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small, quiet banner that slides down from the top for a new customer
/// order, then leaves by itself.
class OrderToast {
  OrderToast._();

  static OverlayEntry? _entry;
  static Timer? _timer;

  static void show(
    BuildContext context, {
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    dismiss();
    HapticFeedback.lightImpact();
    final key = GlobalKey<_ToastCardState>();
    final entry = OverlayEntry(
      builder: (_) => _ToastCard(
        key: key,
        title: title,
        subtitle: subtitle,
        onTap: () {
          dismiss();
          onTap();
        },
        onDismissed: dismiss,
      ),
    );
    _entry = entry;
    overlay.insert(entry);
    _timer = Timer(const Duration(seconds: 4), () async {
      final state = key.currentState;
      if (state != null) await state.hide();
      if (identical(_entry, entry)) dismiss();
    });
  }

  static void dismiss() {
    _timer?.cancel();
    _timer = null;
    _entry?.remove();
    _entry = null;
  }
}

class _ToastCard extends StatefulWidget {
  const _ToastCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.onDismissed,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final VoidCallback onDismissed;

  @override
  State<_ToastCard> createState() => _ToastCardState();
}

class _ToastCardState extends State<_ToastCard>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    reverseDuration: const Duration(milliseconds: 180),
  );
  late final _slide =
      Tween(begin: const Offset(0, -1.2), end: Offset.zero).animate(
    CurvedAnimation(
      parent: _c,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeIn,
    ),
  );

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  Future<void> hide() async {
    if (mounted) await _c.reverse();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final reduce = MediaQuery.of(context).disableAnimations;
    final card = Material(
      color: Colors.transparent,
      child: Dismissible(
        key: const ValueKey('order-toast'),
        direction: DismissDirection.up,
        onDismissed: (_) => widget.onDismissed(),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: AngkorTheme.white,
              borderRadius: BorderRadius.circular(AngkorTheme.radiusMedium),
              boxShadow: AngkorTheme.fabShadow,
            ),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.bellRing,
                  size: 20,
                  color: AngkorTheme.dark,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          S.fullAppName,
                          maxLines: 1,
                          style: tt.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AngkorTheme.dark,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w400,
                          color: AngkorTheme.dark,
                        ),
                      ),
                      Text(
                        widget.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.bodySmall?.copyWith(
                          color: AngkorTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Semantics(
          liveRegion: true,
          button: true,
          label: '${widget.title}. ${widget.subtitle}',
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: reduce
                  ? card
                  : SlideTransition(
                      position: _slide,
                      child: FadeTransition(opacity: _c, child: card),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
