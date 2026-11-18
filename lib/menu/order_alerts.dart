import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'menu_models.dart';
import 'menu_store.dart';

/// The owner's notification inbox: every order a customer placed from their
/// own phone (table QR or pickup), newest first.
///
/// Nothing is stored twice — the list comes straight from [MenuStore], so it
/// can never disagree with the Orders screen. Only "seen up to" is saved.
class OrderAlerts extends ChangeNotifier {
  OrderAlerts(this.menu, {DateTime? seenUntil, this.onSeen})
      : _seenAt = seenUntil {
    menu.addListener(notifyListeners);
  }

  final MenuStore menu;

  /// Persists the "seen up to" time. Null in tests.
  final void Function(DateTime seenUntil)? onSeen;
  DateTime? _seenAt;

  static const maxItems = 60;
  static const _prefsKey = 'kbi_order_alerts_seen_v1';

  static OrderAlerts? _current;

  /// The app-wide inbox, once [load] has run.
  static OrderAlerts? get current => _current;

  /// Loads the inbox for the app-wide menu store.
  static Future<OrderAlerts> load(MenuStore menu) async {
    final existing = _current;
    if (existing != null && identical(existing.menu, menu)) return existing;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    final alerts = OrderAlerts(
      menu,
      seenUntil: raw == null ? null : DateTime.tryParse(raw),
      onSeen: (t) => prefs.setString(_prefsKey, t.toIso8601String()),
    );
    return _current = alerts;
  }

  /// Customer orders, newest first.
  List<MenuOrder> get items => [
        for (final o in menu.orders)
          if (o.source != OrderSource.staff) o,
      ].take(maxItems).toList();

  bool isUnread(MenuOrder o) {
    final seen = _seenAt;
    return seen == null || o.createdAt.isAfter(seen);
  }

  int get unreadCount => items.where(isUnread).length;

  void markAllRead() {
    final list = items;
    if (list.isEmpty) return;
    final latest = list
        .map((o) => o.createdAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final seen = _seenAt;
    if (seen != null && !latest.isAfter(seen)) return;
    _seenAt = latest;
    onSeen?.call(latest);
    notifyListeners();
  }

  @override
  void dispose() {
    menu.removeListener(notifyListeners);
    if (identical(_current, this)) _current = null;
    super.dispose();
  }
}
