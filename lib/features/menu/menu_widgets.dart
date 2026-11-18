import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../core/theme/angkor_theme.dart';
import '../../menu/menu_models.dart';
import '../../menu/menu_photos.dart';
import '../../menu/menu_store.dart';
import '../../menu/menu_strings.dart';
import '../../menu/menu_sync.dart';

/// Makes the [MenuStore] available to the menu screens.
class MenuScope extends InheritedNotifier<MenuStore> {
  const MenuScope({super.key, required MenuStore store, required super.child})
      : super(notifier: store);

  static MenuStore watch(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MenuScope>()!.notifier!;

  static MenuStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<MenuScope>()!.notifier!;
}

/// Makes the optional [MenuSync] available to the menu screens.
/// Null when online ordering is not configured in this build.
class SyncScope extends InheritedNotifier<MenuSync> {
  const SyncScope({super.key, required MenuSync? sync, required super.child})
      : super(notifier: sync);

  static MenuSync? watch(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SyncScope>()?.notifier;

  static MenuSync? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SyncScope>()?.notifier;
}

extension MenuStoreContext on BuildContext {
  /// Menu store that rebuilds this widget on change. Use in build().
  MenuStore get menu => MenuScope.watch(this);

  /// Without subscribing. Use in callbacks.
  MenuStore get menuRead => MenuScope.read(this);

  /// Online sync controller (null when offline-only). Subscribes on build.
  MenuSync? get sync => SyncScope.watch(this);

  /// Without subscribing. Use in callbacks.
  MenuSync? get syncRead => SyncScope.read(this);
}

/// Pushes a full-screen page that can still reach the menu store and sync.
Future<T?> pushMenuPage<T>(BuildContext context, Widget page,
    {bool fullscreenDialog = false}) {
  final store = context.menuRead;
  final sync = context.syncRead;
  return Navigator.of(context).push<T>(MaterialPageRoute(
    fullscreenDialog: fullscreenDialog,
    builder: (_) => MenuScope(
      store: store,
      child: SyncScope(sync: sync, child: page),
    ),
  ));
}

/// Opens a bottom sheet that can still reach the menu store and sync.
Future<T?> showMenuSheet<T>(BuildContext context, Widget child) {
  final store = context.menuRead;
  final sync = context.syncRead;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => MenuScope(
      store: store,
      child: SyncScope(sync: sync, child: child),
    ),
  );
}

/// "$1.50 · 6,000៛" — dollars first, riel at the shop's exchange rate.
String dualPrice(BuildContext context, int cents) {
  final rate = context.store.settings.khrPerUsd;
  return '${Money.usd(cents)} · ${Money.khr(Money.centsToKhr(cents, rate))}';
}

/// Square photo of a menu item, or a quiet placeholder.
class ItemPhoto extends StatelessWidget {
  const ItemPhoto({
    super.key,
    required this.file,
    this.size = 56,
    this.radius = AngkorTheme.radiusMedium,
  });

  final String? file;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final br = BorderRadius.circular(radius);

    Widget placeholder() => Container(
          width: size,
          height: size,
          color: AngkorTheme.lightGray,
          alignment: Alignment.center,
          child: Icon(Icons.restaurant_menu_rounded,
              size: size * 0.36, color: AngkorTheme.gray),
        );

    Widget framed(Widget child) => Container(
          width: size,
          height: size,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AngkorTheme.lightGray,
            borderRadius: br,
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: br,
            border: Border.all(color: AngkorTheme.border),
          ),
          child: child,
        );

    final f = file;
    if (f == null || f.isEmpty) {
      return framed(placeholder());
    }
    if (MenuPhotos.isAsset(f)) {
      return framed(
        Image.asset(
          MenuPhotos.assetPath(f),
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: (size * 3).round(),
          errorBuilder: (_, _, _) => placeholder(),
        ),
      );
    }

    Widget buildFile() {
      final local = MenuPhotos.file(f);
      if (local == null) return framed(placeholder());
      return framed(
        Image.file(
          local,
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: (size * 3).round(),
          errorBuilder: (_, _, _) => placeholder(),
        ),
      );
    }

    if (MenuPhotos.isReady) return buildFile();
    return FutureBuilder(
      future: MenuPhotos.ensureReady(),
      builder: (context, _) => buildFile(),
    );
  }
}

/// Small rounded label, e.g. "Sold out", "Draft", "Ready".
class Tag extends StatelessWidget {
  const Tag(this.text,
      {super.key,
      this.color = AngkorTheme.lightGray,
      this.textColor = AngkorTheme.dark});
  final String text;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
      ),
      child: Text(text,
          style: Theme.of(context)
              .textTheme
              .labelMedium
              ?.copyWith(color: textColor)),
    );
  }
}

class StatusTag extends StatelessWidget {
  const StatusTag(this.status, {super.key});
  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    return switch (status) {
      OrderStatus.newOrder => Tag(ms.status(status),
          color: AngkorTheme.dark, textColor: AngkorTheme.white),
      OrderStatus.rejected || OrderStatus.cancelled => Tag(ms.status(status),
          textColor: AngkorTheme.textSecondary),
      _ => Tag(ms.status(status)),
    };
  }
}

/// Where the order is for: "Table 4", "Takeaway · Dara".
String orderPlace(MS ms, MenuOrder o) {
  final parts = [
    if (o.tableName != null)
      ms.table(o.tableName!)
    else
      o.fulfillment == Fulfillment.takeaway ? ms.takeaway : ms.dineIn,
    if (o.customerName.isNotEmpty) o.customerName,
  ];
  return parts.join(' · ');
}

int minutesSince(DateTime t, DateTime now) =>
    now.difference(t).inMinutes.clamp(0, 1 << 30);

/// The items of an order with their options and notes.
class OrderLinesView extends StatelessWidget {
  const OrderLinesView({
    super.key,
    required this.order,
    this.large = false,
    this.showPrices = true,
  });

  final MenuOrder order;

  /// Bigger text for the kitchen display.
  final bool large;
  final bool showPrices;

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final tt = Theme.of(context).textTheme;
    final nameStyle = large ? tt.headlineSmall : tt.titleMedium;
    final optStyle = large ? tt.bodyLarge : tt.bodyMedium;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final l in order.lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: large ? 44 : 32,
                  child: Text('${l.quantity}×',
                      style: nameStyle?.copyWith(fontWeight: FontWeight.w700)),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(ms.name(l.name), style: nameStyle),
                      if (l.options.isNotEmpty)
                        Text(
                          l.options
                              .map((o) => ms.name(o.choiceName))
                              .join(', '),
                          style: optStyle,
                        ),
                      if (l.note.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.sticky_note_2_outlined,
                                  size: large ? 18 : 15,
                                  color: AngkorTheme.textSecondary),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(l.note,
                                    style: optStyle?.copyWith(
                                        color: AngkorTheme.dark,
                                        fontWeight: FontWeight.w600)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                if (showPrices)
                  Text(Money.usd(l.totalCents), style: tt.titleSmall),
              ],
            ),
          ),
        if (order.note.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AngkorTheme.lightGray,
              borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
            ),
            child: Text(order.note,
                style: optStyle?.copyWith(
                    color: AngkorTheme.dark, fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }
}
