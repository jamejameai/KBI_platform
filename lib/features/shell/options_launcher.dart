import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../menu/menu_store.dart';
import '../../menu/menu_strings.dart';
import '../analytics/analytics_screen.dart';
import '../debts/debts_screen.dart';
import '../menu/menu_screen.dart';
import '../more/ai_settings_screen.dart';
import '../more/more_screen.dart';
import '../more/plans_screen.dart';
import '../more/report_screen.dart';
import '../more/shop_info_screen.dart';
import '../more/suppliers_screen.dart';
import '../records/records_screen.dart';
import '../stock/stock_screen.dart';

/// Everything the app can do, one tap away from the Options tab.
enum Feature {
  records,
  stock,
  debts,
  menu,
  analytics,
  report,
  suppliers,
  shopInfo,
  language,
  exchangeRate,
  ai,
  plans,
  settings,
}

/// Daily operational features shown on Home.
const dailyFeatures = [
  Feature.records,
  Feature.stock,
  Feature.debts,
  Feature.menu,
  Feature.analytics,
  Feature.suppliers,
];

/// Shop configuration and account features shown on Home.
const shopFeatures = [
  Feature.shopInfo,
  Feature.language,
  Feature.exchangeRate,
  Feature.ai,
  Feature.plans,
  Feature.settings,
];

const _daily = [
  Feature.report,
  ...dailyFeatures,
];
const _shop = shopFeatures;

/// Opens [f]: pushes its screen, or shows its small editor.
Future<void> openFeature(
  BuildContext context,
  Feature f, {
  MenuStore? menu,
}) async {
  Future<void> push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  switch (f) {
    case Feature.records:
      return push(const RecordsScreen());
    case Feature.stock:
      return push(const StockScreen());
    case Feature.debts:
      return push(const DebtsScreen());
    case Feature.menu:
      return push(const MenuScreen());
    case Feature.analytics:
      return push(AnalyticsScreen(menu: menu));
    case Feature.report:
      return push(const ReportScreen());
    case Feature.suppliers:
      return push(const SuppliersScreen());
    case Feature.shopInfo:
      return push(const ShopInfoScreen());
    case Feature.language:
      return chooseLanguage(context);
    case Feature.exchangeRate:
      return editExchangeRate(context);
    case Feature.ai:
      return push(const AiSettingsScreen());
    case Feature.plans:
      return push(const PlansScreen());
    case Feature.settings:
      return push(const MoreScreen());
  }
}

/// Two big, plain choices — readable whichever language is showing now.
Future<void> chooseLanguage(BuildContext context) async {
  final store = context.storeRead;
  final title = context.sRead.chooseLanguage;
  final current = store.settings.languageCode;
  final picked = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) {
      final tt = Theme.of(ctx).textTheme;
      Widget option(String code, String label) => ListTile(
            minTileHeight: 56,
            title: Text(label, style: tt.titleMedium),
            trailing: current == code
                ? const Icon(
                    LucideIcons.check,
                    size: 20,
                    color: AngkorTheme.dark,
                  )
                : null,
            onTap: () => Navigator.pop(ctx, code),
          );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: tt.titleLarge),
              const SizedBox(height: 8),
              option('km', 'ភាសាខ្មែរ'),
              option('en', 'English'),
            ],
          ),
        ),
      );
    },
  );
  if (picked != null && picked != current) {
    store.updateSettings(languageCode: picked);
  }
}

/// Full-screen launcher: the app blurs away and every feature appears as a
/// clean borderless white tile on the grouped background.
Future<Feature?> showOptionsLauncher(BuildContext context, {MenuStore? menu}) {
  HapticFeedback.selectionClick();
  return Navigator.of(context).push<Feature>(
    PageRouteBuilder<Feature>(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: context.sRead.close,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, animation, _) =>
          OptionsLauncher(animation: animation, menu: menu),
    ),
  );
}

class OptionsLauncher extends StatelessWidget {
  const OptionsLauncher({super.key, required this.animation, this.menu});

  final Animation<double> animation;
  final MenuStore? menu;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final reduce = MediaQuery.of(context).disableAnimations;
    final fade = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
    );

    final sections = [(s.dailyWork, _daily), (s.shopAndSettings, _shop)];
    final textScale =
        MediaQuery.textScalerOf(context).scale(14).clamp(14, 28) / 14;
    var index = 0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // Frosted backdrop. Tapping it closes the launcher.
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: AnimatedBuilder(
                animation: fade,
                builder: (_, _) => BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: 24 * fade.value,
                    sigmaY: 24 * fade.value,
                  ),
                  child: ColoredBox(
                    color: AngkorTheme.lightGray.withValues(
                      alpha: 0.88 * fade.value,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: FadeTransition(
              opacity: fade,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 16, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(s.allFeatures, style: tt.headlineLarge),
                          ),
                        ),
                        _CloseButton(label: s.close),
                      ],
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) => SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: (box.maxHeight - 32).clamp(0, 9999),
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 480),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final (title, features) in sections) ...[
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        8,
                                        16,
                                        8,
                                        10,
                                      ),
                                      child: Text(
                                        title,
                                        style: tt.bodySmall?.copyWith(
                                          color: AngkorTheme.textSecondary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    GridView(
                                      gridDelegate:
                                          SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 3,
                                        mainAxisSpacing: 10,
                                        crossAxisSpacing: 10,
                                        mainAxisExtent: 68 + 46 * textScale,
                                      ),
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      children: [
                                        for (final f in features)
                                          _Staggered(
                                            animation: animation,
                                            index: index++,
                                            reduceMotion: reduce,
                                            child: _FeatureBox(
                                              feature: f,
                                              menu: menu,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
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

/// Subtle fade and upward settle for each feature tile.
class _Staggered extends StatelessWidget {
  const _Staggered({
    required this.animation,
    required this.index,
    required this.reduceMotion,
    required this.child,
  });

  final Animation<double> animation;
  final int index;
  final bool reduceMotion;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion) return child;
    final start = (0.05 + index * 0.025).clamp(0.0, 0.55);
    final curve = CurvedAnimation(
      parent: animation,
      curve: Interval(
        start,
        (start + 0.45).clamp(0.0, 1.0),
        curve: Curves.easeOutCubic,
      ),
      reverseCurve: Curves.easeIn,
    );
    return AnimatedBuilder(
      animation: curve,
      child: child,
      builder: (_, c) {
        final v = curve.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - v)),
            child: c,
          ),
        );
      },
    );
  }
}

class _FeatureBox extends StatefulWidget {
  const _FeatureBox({required this.feature, this.menu});
  final Feature feature;
  final MenuStore? menu;

  @override
  State<_FeatureBox> createState() => _FeatureBoxState();
}

class _FeatureBoxState extends State<_FeatureBox> {
  bool _down = false;

  (Widget, String, String?) _content(BuildContext context) {
    final s = context.s;
    final settings = context.store.settings;
    return switch (widget.feature) {
      Feature.records => (
          const Icon(LucideIcons.receiptText, size: 20, color: AngkorTheme.dark),
          s.navRecords,
          null,
        ),
      Feature.stock => (
          const Icon(LucideIcons.package, size: 20, color: AngkorTheme.dark),
          s.navStock,
          null,
        ),
      Feature.debts => (
          const Icon(LucideIcons.users, size: 20, color: AngkorTheme.dark),
          s.navDebts,
          null,
        ),
      Feature.menu => (
          const Icon(LucideIcons.utensils, size: 20, color: AngkorTheme.dark),
          context.ms.toolTitle,
          null,
        ),
      Feature.analytics => (
          const Icon(
            LucideIcons.chartNoAxesColumn,
            size: 20,
            color: AngkorTheme.dark,
          ),
          s.navAnalytics,
          null,
        ),
      Feature.report => (
          const Icon(
            LucideIcons.fileChartColumn,
            size: 20,
            color: AngkorTheme.dark,
          ),
          s.reportTitle,
          null,
        ),
      Feature.suppliers => (
          const Icon(LucideIcons.truck, size: 20, color: AngkorTheme.dark),
          s.suppliers,
          null,
        ),
      Feature.shopInfo => (
          const Icon(LucideIcons.store, size: 20, color: AngkorTheme.dark),
          s.shopInfoShort,
          null,
        ),
      Feature.language => (
          const Icon(LucideIcons.languages, size: 20, color: AngkorTheme.dark),
          s.language,
          settings.isKhmer ? 'ខ្មែរ' : 'English',
        ),
      Feature.exchangeRate => (
          const Icon(
            LucideIcons.arrowLeftRight,
            size: 20,
            color: AngkorTheme.dark,
          ),
          s.exchangeRate,
          '\$1 = ${Money.khr(settings.khrPerUsd)}',
        ),
      Feature.ai => (
          const KbiAiIcon(size: 20, color: AngkorTheme.dark),
          s.aiSettingsShort,
          null,
        ),
      Feature.plans => (
          const Icon(LucideIcons.crown, size: 20, color: AngkorTheme.dark),
          s.plans,
          s.planName(settings.plan),
        ),
      Feature.settings => (
          const Icon(LucideIcons.settings, size: 20, color: AngkorTheme.dark),
          s.settingsTitle,
          null,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final (iconWidget, label, value) = _content(context);
    final menu = widget.menu;

    final box = DecoratedBox(
      decoration: BoxDecoration(
        color: AngkorTheme.white,
        borderRadius: BorderRadius.circular(AngkorTheme.radiusMedium),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
        child: LayoutBuilder(
          builder: (context, c) => FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: c.maxWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 32,
                    height: 32,
                    child: Center(child: iconWidget),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: tt.labelMedium?.copyWith(
                      fontSize: 13,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      color: AngkorTheme.dark,
                    ),
                  ),
                  if (value != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.labelSmall?.copyWith(
                        fontSize: 11,
                        color: AngkorTheme.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      label: value == null ? label : '$label, $value',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: () {
          HapticFeedback.lightImpact();
          Navigator.of(context).pop(widget.feature);
        },
        child: AnimatedOpacity(
          opacity: _down ? 0.72 : 1,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
          child: Stack(
            children: [
              Positioned.fill(child: box),
              if (widget.feature == Feature.menu && menu != null)
                Positioned(top: 8, right: 8, child: _CountBadge(menu: menu)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Orange count of new menu orders waiting to be accepted.
class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.menu});
  final MenuStore menu;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: menu,
      builder: (context, _) {
        final n = menu.newOrderCount;
        if (n == 0) return const SizedBox.shrink();
        return Container(
          constraints: const BoxConstraints(minWidth: 22),
          height: 22,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AngkorTheme.warning,
            borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
          ),
          child: Text(
            '$n',
            style: tt.labelSmall?.copyWith(
              color: AngkorTheme.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      },
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: label,
      onPressed: () => Navigator.of(context).pop(),
      style: IconButton.styleFrom(
        backgroundColor: AngkorTheme.white,
        minimumSize: const Size(44, 44),
      ),
      icon: const Icon(LucideIcons.x, size: 20),
    );
  }
}
