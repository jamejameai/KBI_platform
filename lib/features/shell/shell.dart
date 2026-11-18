import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/theme/angkor_theme.dart';
import '../../menu/menu_models.dart';
import '../../menu/menu_store.dart';
import '../../core/money.dart';
import '../../core/services/order_alert_service.dart';
import '../../menu/menu_strings.dart';
import '../../menu/order_alerts.dart';
import '../../menu/remote/menu_remote.dart';
import '../../menu/wifi_menu_server.dart';
import '../assistant/assistant_screen.dart';
import '../home/home_screen.dart';
import '../menu/menu_widgets.dart' show orderPlace;
import '../notifications/notifications_screen.dart';
import 'options_launcher.dart';

/// Tab indexes. Options is not a tab: it opens the feature launcher.
class Tabs {
  static const home = 0;
  static const assistant = 1;
  static const options = 2;
}

/// Three-item bottom bar: Home, AI and Options. Everything else is one tap
/// away in the Options launcher.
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
  bool _optionsOpen = false;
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
    // Back from the background: the Wi-Fi (and its address) may have changed.
    if (state == AppLifecycleState.resumed && Shell.autoStartWifiMenu) {
      _startWifiMenu();
    }
  }

  /// Customers' QR orders reach this phone with no setup: no address to
  /// type, no account. Skipped when the build talks to a hosted server.
  Future<void> _startWifiMenu() async {
    if (RemoteConfig.enabled) return;
    try {
      final menu = await MenuStore.shared();
      final alerts = await OrderAlerts.load(menu);
      if (!mounted) return;
      final ring = OrderAlertService.instance;
      await ring.init(onOpen: () {
        if (mounted) openNotifications(context, alerts);
      });
      // Asked once, the first time the shop starts taking orders.
      if (menu.hasMenu) await ring.requestPermission();
      if (!mounted) return;
      if (_menu != menu || _alerts != alerts) {
        setState(() {
          _menu = menu;
          _alerts = alerts;
        });
      }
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
      debugPrint('KBI Wi-Fi menu did not start: $e');
    }
  }

  /// A new customer order: chime + light banner while KBI is open, a
  /// system notification with sound while it isn't. The order also waits
  /// in Notifications and on the Orders screen.
  void _announce(MenuOrder order) {
    if (!mounted) return;
    final ms = context.msRead;
    final alerts = _alerts;
    final title = '${ms.newOrder} ${order.ticket} · ${orderPlace(ms, order)}';
    final body = '${orderSummary(ms, order)} · ${Money.usd(order.totalCents)}';
    OrderAlertService.instance
        .announce(title: title, body: body, foreground: _onScreen);
    if (!_onScreen) return;
    OrderToast.show(
      context,
      title: title,
      subtitle: body,
      onTap: () => alerts != null
          ? openNotifications(context, alerts)
          : openFeature(context, Feature.menu),
    );
  }


  void _open(int i) => setState(() => _index = i);

  Future<void> _openOptions() async {
    setState(() => _optionsOpen = true);
    final picked = await showOptionsLauncher(context, menu: _menu);
    if (!mounted) return;
    setState(() => _optionsOpen = false);
    if (picked != null) await openFeature(context, picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final inAssistant = _index == Tabs.assistant;
    final menu = _menu;

    Widget optionsIcon(IconData icon) {
      final base = Icon(icon);
      if (menu == null) return base;
      return ListenableBuilder(
        listenable: menu,
        builder: (_, _) => Badge(
          isLabelVisible: menu.newOrderCount > 0,
          backgroundColor: AngkorTheme.warning,
          label: Text('${menu.newOrderCount}'),
          child: base,
        ),
      );
    }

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
              alerts: _alerts,
            ),
            AssistantScreen(
              isActive: inAssistant,
              onBackToHome: () => _open(Tabs.home),
            ),
          ],
        ),
        bottomNavigationBar: inAssistant
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Divider(),
                  NavigationBar(
                    selectedIndex: _optionsOpen ? Tabs.options : _index,
                    onDestinationSelected: (i) =>
                        i == Tabs.options ? _openOptions() : _open(i),
                    destinations: [
                      NavigationDestination(
                        icon: const Icon(Icons.home_outlined),
                        selectedIcon: const Icon(Icons.home_rounded),
                        label: s.navHome,
                      ),
                      NavigationDestination(
                        icon: const Icon(Icons.auto_awesome_outlined),
                        selectedIcon: const Icon(Icons.auto_awesome),
                        label: s.navAi,
                      ),
                      NavigationDestination(
                        icon: optionsIcon(Icons.grid_view_outlined),
                        selectedIcon: optionsIcon(Icons.grid_view_rounded),
                        label: s.navOptions,
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}
