import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../core/services/order_alert_service.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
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

/// Three-destination bottom bar: Home · AI · Options.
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
    if (state == AppLifecycleState.resumed && Shell.autoStartWifiMenu) {
      _startWifiMenu();
    }
  }

  Future<void> _startWifiMenu() async {
    if (RemoteConfig.enabled) return;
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

  Future<void> _openOptions() async {
    setState(() => _optionsOpen = true);
    final picked = await showOptionsLauncher(context, menu: _menu);
    if (!mounted) return;
    setState(() => _optionsOpen = false);
    if (picked != null) await openFeature(context, picked, menu: _menu);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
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
        bottomNavigationBar: inAssistant
            ? null
            : KbiBottomBar(
                selectedIndex: _index,
                optionsOpen: _optionsOpen,
                menu: _menu,
                homeLabel: s.navHome,
                aiLabel: s.navAi,
                optionsLabel: s.navOptions,
                onSelectTab: _open,
                onOpenOptions: _openOptions,
              ),
      ),
    );
  }
}

/// Clean 3-item bottom navigation bar: Home · AI · Options.
/// Selected state uses ink (#171A18) and semibold label weight, never a
/// different icon style or brand colour.
class KbiBottomBar extends StatelessWidget {
  const KbiBottomBar({
    super.key,
    required this.selectedIndex,
    required this.optionsOpen,
    required this.menu,
    required this.homeLabel,
    required this.aiLabel,
    required this.optionsLabel,
    required this.onSelectTab,
    required this.onOpenOptions,
  });

  final int selectedIndex;
  final bool optionsOpen;
  final MenuStore? menu;
  final String homeLabel;
  final String aiLabel;
  final String optionsLabel;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onOpenOptions;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AngkorTheme.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(height: 0.6, thickness: 0.6),
          SafeArea(
            top: false,
            child: SizedBox(
              height: 60,
              child: Row(
                children: [
                  Expanded(
                    child: _NavTabButton(
                      icon: const Icon(LucideIcons.house, size: 24),
                      label: homeLabel,
                      selected: !optionsOpen && selectedIndex == Tabs.home,
                      onTap: () => onSelectTab(Tabs.home),
                    ),
                  ),
                  Expanded(
                    child: _NavTabButton(
                      icon: const KbiAiIcon(size: 24),
                      label: aiLabel,
                      selected:
                          !optionsOpen && selectedIndex == Tabs.assistant,
                      onTap: () => onSelectTab(Tabs.assistant),
                    ),
                  ),
                  Expanded(
                    child: _NavTabButton(
                      icon: const Icon(LucideIcons.layoutGrid, size: 24),
                      label: optionsLabel,
                      selected: optionsOpen,
                      badgeMenu: menu,
                      onTap: onOpenOptions,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavTabButton extends StatelessWidget {
  const _NavTabButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeMenu,
  });

  final Widget icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final MenuStore? badgeMenu;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final iconColor = selected ? AngkorTheme.dark : AngkorTheme.gray;
    final labelColor =
        selected ? AngkorTheme.dark : AngkorTheme.textSecondary;

    Widget iconWidget = IconTheme(
      data: IconThemeData(size: 24, color: iconColor),
      child: icon,
    );
    if (badgeMenu != null) {
      iconWidget = ListenableBuilder(
        listenable: badgeMenu!,
        builder: (_, _) => Badge(
          isLabelVisible: badgeMenu!.newOrderCount > 0,
          backgroundColor: AngkorTheme.warning,
          label: Text('${badgeMenu!.newOrderCount}'),
          child: IconTheme(
            data: IconThemeData(size: 24, color: iconColor),
            child: icon,
          ),
        ),
      );
    }

    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              iconWidget,
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.labelSmall?.copyWith(
                  fontSize: 11,
                  fontWeight:
                      selected ? FontWeight.w600 : FontWeight.w400,
                  color: labelColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
