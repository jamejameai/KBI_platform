import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app_scope.dart';
import '../../core/i18n/strings.dart';
import '../../core/money.dart';
import '../../core/services/kbi_order_bridge.dart';
import '../../core/services/order_alert_service.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../menu/menu_models.dart';
import '../../menu/menu_store.dart';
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

/// Customer orders, newest first: "Unread" until the owner has seen them.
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
            const SizedBox(height: 12),
            const _KbiLiveOrdersCard(),
            const SizedBox(height: 20),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 32),
                child: EmptyState(
                  icon: LucideIcons.bell,
                  title: s.noNotifications,
                  body: s.noNotificationsBody,
                ),
              ),
            if (fresh.isNotEmpty) ...[
              _Header(s.newSection, count: fresh.length),
              GroupSection(
                dividerIndent: 64,
                children: [
                  for (final o in fresh) _AlertTile(order: o, fresh: true),
                ],
              ),
              const SizedBox(height: 20),
            ],
            if (earlier.isNotEmpty) ...[
              _Header(s.earlierSection, count: earlier.length),
              GroupSection(
                dividerIndent: 64,
                children: [for (final o in earlier) _AlertTile(order: o)],
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Modern sound control card with instant chime preview.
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
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              height: 40,
              width: 40,
              decoration: BoxDecoration(
                color: on ? AngkorTheme.dark : AngkorTheme.surfaceSubtle,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                on ? LucideIcons.volume2 : LucideIcons.volumeX,
                size: 19,
                color: on ? AngkorTheme.lightGreen : AngkorTheme.gray,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.orderSound,
                    style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 1),
                  Text(s.orderSoundHelp, style: tt.bodySmall),
                ],
              ),
            ),
            TextButton(
              onPressed: on ? ring.playChime : null,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 36),
              ),
              child: Text(s.testSound),
            ),
            Switch(value: on, onChanged: ring.setSoundOn),
          ],
        ),
      ),
    );
  }
}

/// Connects the mobile app directly to the KBI Laravel server so orders placed
/// in Telegram Mini App & Digital Menu ring on this phone in real time.
class _KbiLiveOrdersCard extends StatelessWidget {
  const _KbiLiveOrdersCard();

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final bridge = KbiOrderBridge.instance;

    return ListenableBuilder(
      listenable: bridge,
      builder: (context, _) {
        final connected = bridge.isConnected;
        return AppCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Row(
            children: [
              Container(
                height: 40,
                width: 40,
                decoration: BoxDecoration(
                  color: connected
                      ? AngkorTheme.paleGreen
                      : AngkorTheme.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  LucideIcons.send,
                  size: 18,
                  color: connected ? AngkorTheme.emeraldDeep : AngkorTheme.dark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (connected) ...[
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: AngkorTheme.sage,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            connected ? s.kbiLiveActive : s.kbiLiveOrders,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tt.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: connected
                                  ? AngkorTheme.emeraldDeep
                                  : AngkorTheme.dark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      connected
                          ? [
                              if (bridge.businessName.isNotEmpty)
                                bridge.businessName,
                              if (bridge.email != null) bridge.email!,
                            ].join(' · ')
                          : s.kbiLiveOrdersHint,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (connected)
                TextButton(
                  onPressed: bridge.disconnect,
                  style: TextButton.styleFrom(
                    foregroundColor: AngkorTheme.error,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: Text(s.kbiDisconnect),
                )
              else
                FilledButton(
                  onPressed: () => _openConnectSheet(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: AngkorTheme.dark,
                    foregroundColor: AngkorTheme.white,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    s.connectKbiServer,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openConnectSheet(BuildContext context) {
    final menu = context.menuRead;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _KbiConnectSheet(menu: menu),
    );
  }
}

class _KbiConnectSheet extends StatefulWidget {
  const _KbiConnectSheet({required this.menu});
  final MenuStore menu;

  @override
  State<_KbiConnectSheet> createState() => _KbiConnectSheetState();
}

class _KbiConnectSheetState extends State<_KbiConnectSheet> {
  late final _url = TextEditingController(
    text: KbiOrderBridge.instance.serverUrl.isNotEmpty
        ? KbiOrderBridge.instance.serverUrl
        : KbiOrderBridge.defaultServerUrl,
  );
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final bridge = KbiOrderBridge.instance;
      await bridge.attach(widget.menu);
      await bridge.connect(
        serverUrl: _url.text,
        email: _email.text,
        password: _password.text,
      );
      await OrderAlertService.instance.requestPermission();
      if (mounted) Navigator.of(context).pop();
    } on KbiBridgeException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.connectKbiServer, style: tt.titleLarge),
          const SizedBox(height: 4),
          Text(s.kbiLiveOrdersHint, style: tt.bodySmall),
          const SizedBox(height: 16),
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: s.kbiServerUrl,
              hintText: 'https://your-kbi-domain.com',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: s.kbiEmail,
              hintText: 'owner@demo.kbi.test',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: InputDecoration(labelText: s.kbiPassword),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: tt.bodySmall?.copyWith(color: AngkorTheme.error),
            ),
          ],
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _busy ? null : _submit,
            child: Text(_busy ? s.kbiConnecting : s.connectKbiServer),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text, {this.count = 0});
  final String text;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        child: Row(
          children: [
            Text(
              text,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AngkorTheme.dark,
                  ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AngkorTheme.surfaceSubtle,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: AngkorTheme.boxBorder,
                    width: AngkorTheme.cardBorderWidth,
                  ),
                ),
                child: Text(
                  '$count',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AngkorTheme.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ],
        ),
      );
}

/// "2× Iced coffee, 1× Num pang" — short enough for one line.
String orderSummary(MS ms, MenuOrder o) =>
    o.lines.map((l) => '${l.quantity}× ${ms.name(l.name)}').join(', ');

class _AlertTile extends StatefulWidget {
  const _AlertTile({required this.order, this.fresh = false});
  final MenuOrder order;
  final bool fresh;

  @override
  State<_AlertTile> createState() => _AlertTileState();
}

class _AlertTileState extends State<_AlertTile> {
  bool _busy = false;

  Future<void> _accept() async {
    if (_busy) return;
    await advanceOrder(
      context,
      widget.order,
      OrderStatus.accepted,
      onBusyChanged: (b) {
        if (mounted) setState(() => _busy = b);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final now = context.menu.now();
    final o = widget.order;
    final isTelegram = o.source == OrderSource.telegram;
    final isTable = o.source == OrderSource.tableQr;

    final badgeBg = isTelegram
        ? AngkorTheme.paleGreen
        : (widget.fresh ? AngkorTheme.dark : AngkorTheme.surfaceSubtle);
    final badgeFg = isTelegram
        ? AngkorTheme.emeraldDeep
        : (widget.fresh ? AngkorTheme.white : AngkorTheme.dark);
    final icon = isTelegram
        ? LucideIcons.send
        : (isTable ? LucideIcons.utensils : LucideIcons.shoppingBag);

    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => showMenuSheet(context, OrderDetailSheet(orderId: o.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    height: 42,
                    width: 42,
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(icon, size: 19, color: badgeFg),
                  ),
                  if (widget.fresh)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: AngkorTheme.sage,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AngkorTheme.white,
                            width: 1.8,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              S.fullAppName,
                              maxLines: 1,
                              style: tt.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AngkorTheme.textSecondary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isTelegram
                                ? AngkorTheme.paleGreen
                                : AngkorTheme.surfaceSubtle,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            ms.source(o.source),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isTelegram
                                  ? AngkorTheme.emeraldDeep
                                  : AngkorTheme.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          ms.minutesAgo(minutesSince(o.createdAt, now)),
                          style: tt.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${o.ticket} · ${orderPlace(ms, o)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AngkorTheme.dark,
                      ),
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
                    const SizedBox(height: 8),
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
                        if (o.status == OrderStatus.newOrder) ...[
                          FilledButton(
                            onPressed: _busy ? null : _accept,
                            style: FilledButton.styleFrom(
                              backgroundColor: AngkorTheme.dark,
                              foregroundColor: AngkorTheme.white,
                              minimumSize: const Size(0, 30),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              s.acceptNow,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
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

/// A modern dark-luxury floating notification card that slides down from the
/// top when a new order arrives, rings with sound, and offers 1-tap Accept.
class OrderToast {
  OrderToast._();

  static OverlayEntry? _entry;
  static Timer? _timer;

  static void show(
    BuildContext context, {
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    String? channelLabel,
    String? amount,
    bool isTelegram = false,
    VoidCallback? onAccept,
    String? acceptLabel,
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
        channelLabel: channelLabel,
        amount: amount,
        isTelegram: isTelegram,
        acceptLabel: acceptLabel,
        onAccept: onAccept == null
            ? null
            : () {
                dismiss();
                onAccept();
              },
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
    this.channelLabel,
    this.amount,
    this.isTelegram = false,
    this.onAccept,
    this.acceptLabel,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final VoidCallback onDismissed;
  final String? channelLabel;
  final String? amount;
  final bool isTelegram;
  final VoidCallback? onAccept;
  final String? acceptLabel;

  @override
  State<_ToastCard> createState() => _ToastCardState();
}

class _ToastCardState extends State<_ToastCard>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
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
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: AngkorTheme.heroGradient,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AngkorTheme.white.withValues(alpha: 0.12),
                width: 0.8,
              ),
              boxShadow: AngkorTheme.floatingBarShadow,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 3,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AngkorTheme.sage,
                        AngkorTheme.lightGreen,
                        AngkorTheme.sage,
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            height: 42,
                            width: 42,
                            decoration: BoxDecoration(
                              color: AngkorTheme.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              widget.isTelegram
                                  ? LucideIcons.send
                                  : LucideIcons.bellRing,
                              size: 20,
                              color: AngkorTheme.lightGreen,
                            ),
                          ),
                          Positioned(
                            right: -2,
                            top: -2,
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: AngkorTheme.sage,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AngkorTheme.dark,
                                  width: 1.8,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      S.fullAppName,
                                      maxLines: 1,
                                      style: tt.labelMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: AngkorTheme.lightGreen,
                                      ),
                                    ),
                                  ),
                                ),
                                if (widget.channelLabel != null &&
                                    widget.channelLabel!.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AngkorTheme.white
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      widget.channelLabel!,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: AngkorTheme.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AngkorTheme.white,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              widget.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.bodySmall?.copyWith(
                                color: AngkorTheme.white.withValues(alpha: 0.78),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (widget.onAccept != null &&
                          widget.acceptLabel != null) ...[
                        const SizedBox(width: 10),
                        FilledButton(
                          onPressed: widget.onAccept,
                          style: FilledButton.styleFrom(
                            backgroundColor: AngkorTheme.sage,
                            foregroundColor: AngkorTheme.white,
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            widget.acceptLabel!,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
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
