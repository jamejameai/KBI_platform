import 'package:flutter/widgets.dart';

import 'core/i18n/strings.dart';
import 'data/store.dart';

/// Makes the [BusinessStore] available to every screen and rebuilds
/// listeners whenever the data changes.
class AppScope extends InheritedNotifier<BusinessStore> {
  const AppScope({super.key, required BusinessStore store, required super.child})
      : super(notifier: store);

  static BusinessStore watch(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static BusinessStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

extension AppContext on BuildContext {
  /// Store that rebuilds this widget on change. Use in build().
  BusinessStore get store => AppScope.watch(this);

  /// Store without subscribing. Use in callbacks.
  BusinessStore get storeRead => AppScope.read(this);

  /// Localised strings for the current language.
  S get s => S(AppScope.watch(this).settings.isKhmer);

  /// Strings without subscribing. Use in callbacks.
  S get sRead => S(AppScope.read(this).settings.isKhmer);
}
