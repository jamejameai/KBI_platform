import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../core/services/kbi_order_bridge.dart';
import '../../core/services/order_alert_service.dart';
import '../../menu/menu_models.dart';
import '../../menu/menu_store.dart';
import '../../menu/menu_strings.dart';
import '../../menu/order_alerts.dart';
import '../../menu/remote/menu_remote.dart';
import '../../menu/wifi_menu_server.dart';
import '../analytics/analytics_screen.dart';
import '../assistant/assistant_screen.dart';
import '../home/home_screen.dart';
import '../menu/menu_widgets.dart' show orderPlace;
import '../notifications/notifications_screen.dart';
import 'options_launcher.dart';

/// Primary screen indexes hosted in [Shell]'s [IndexedStack].
class Tabs {
  static const home = 0;
  static const assistant = 1;
}

/// Footerless two-view shell hosting [HomeScreen] and full-screen
/// [AssistantScreen] (opened from the navbar AI button).
class Shell extends StatefulWidget {
  const Shell({super.key});

  /// Starts the Wi-Fi customer menu with the app. Off under `flutter test`.
  static bool autoStartWifiMenu =
      !kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST');

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int _index = Tabs.home;
  MenuStore? _menu;
  OrderAlerts? _alerts;

  /// Whether KBI is on screen: chime + banner when it is, a system
  /// notification with sound when it isn't.
  bool _onScreen = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _menu = MenuStore.current;
    _alerts = OrderAlerts.current;
    if (Shell.autoStartWifiMenu) _startWifiMenu();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _onScreen = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed && Shell.autoStartWifiMenu) {
      _startWifiMenu();
      if (KbiOrderBridge.instance.isConnected) {
        unawaited(KbiOrderBridge.instance.pollNow());
      }
    }
  }

  Future<void> _startWifiMenu() async {
    try {
      final menu = await MenuStore.shared();
      final alerts = await OrderAlerts.load(menu);
      if (!mounted) return;
      final ring = OrderAlertService.instance;
      await ring.init(
        onOpen: () {
          if (mounted) openNotifications(context, alerts);
        },
      );
      final bridge = KbiOrderBridge.instance;
      await bridge.attach(menu, onNewOrder: _announce);
      if (menu.hasMenu || bridge.isConnected) await ring.requestPermission();
      if (!mounted) return;
      if (_menu != menu || _alerts != alerts) {
        setState(() {
          _menu = menu;
          _alerts = alerts;
        });
      }
      if (RemoteConfig.enabled) return;
      final business = context.storeRead;
      await WifiMenuServer.shared.start(
        menu,
        () => (
          name: business.settings.businessName,
          khrPerUsd: business.settings.khrPerUsd,
        ),
        onNewOrder: _announce,
      );
    } catch (e) {
      debugPrint('KBI live order listener did not start: $e');
    }
  }

  void _announce(MenuOrder order) {
    if (!mounted) return;
    final ms = context.msRead;
    final s = context.sRead;
    final alerts = _alerts;
    final channelLabel = ms.source(order.source);
    final amount = Money.usd(order.totalCents);
    final title = '${ms.newOrder} ${order.ticket} · ${orderPlace(ms, order)}';
    final body = '${orderSummary(ms, order)} · $amount';
    OrderAlertService.instance.announce(
      title: title,
      body: body,
      foreground: _onScreen,
      channelLabel: channelLabel,
      amount: amount,
    );
    if (!_onScreen) return;
    OrderToast.show(
      context,
      title: title,
      subtitle: body,
      channelLabel: channelLabel,
      amount: amount,
      isTelegram: order.source == OrderSource.telegram,
      acceptLabel: order.status == OrderStatus.newOrder ? s.acceptNow : null,
      onAccept: order.status == OrderStatus.newOrder
          ? () => _quickAccept(order)
          : null,
      onTap: () => alerts != null
          ? openNotifications(context, alerts)
          : openFeature(context, Feature.menu, menu: _menu),
    );
  }

  Future<void> _quickAccept(MenuOrder order) async {
    try {
      if (KbiOrderBridge.isKbiOrder(order) &&
          KbiOrderBridge.instance.isConnected) {
        await KbiOrderBridge.instance
            .updateOrderStatus(order, OrderStatus.accepted);
      } else {
        _menu?.setStatus(order.id, OrderStatus.accepted);
      }
    } catch (e) {
      debugPrint('KBI quick accept failed: $e');
    }
  }

  void _open(int i) {
    if (_index == i) return;
    HapticFeedback.selectionClick();
    setState(() => _index = i);
  }

  void _pushAnalytics() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AnalyticsScreen(menu: _menu),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inAssistant = _index == Tabs.assistant;

    return PopScope(
      canPop: !inAssistant,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && inAssistant) _open(Tabs.home);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            HomeScreen(
              onOpenAssistant: () => _open(Tabs.assistant),
              onOpenAnalytics: _pushAnalytics,
              alerts: _alerts,
              menu: _menu,
            ),
            AssistantScreen(
              isActive: inAssistant,
              onBackToHome: () => _open(Tabs.home),
            ),
          ],
        ),
      ),
    );
  }
}
