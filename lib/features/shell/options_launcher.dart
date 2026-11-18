import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../core/theme/angkor_theme.dart';
import '../../menu/menu_store.dart';
import '../../menu/menu_strings.dart';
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
  report,
  suppliers,
  shopInfo,
  language,
  exchangeRate,
  ai,
  plans,
  settings,
}

const _daily = [
  Feature.records,
  Feature.stock,
  Feature.debts,
  Feature.menu,
  Feature.report,
  Feature.suppliers,
];
const _shop = [
  Feature.shopInfo,
  Feature.language,
  Feature.exchangeRate,
  Feature.ai,
  Feature.plans,
  Feature.settings,
];

/// Opens [f]: pushes its screen, or shows its small editor.
Future<void> openFeature(BuildContext context, Feature f) async {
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
            ? const Icon(Icons.check_rounded, color: AngkorTheme.dark)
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
/// box in the middle of the screen. Returns the feature that was tapped.
Future<Feature?> showOptionsLauncher(BuildContext context, {MenuStore? menu}) {
  HapticFeedback.selectionClick();
  return Navigator.of(context).push<Feature>(
    PageRouteBuilder<Feature>(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: context.sRead.close,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 420),
      reverseTransitionDuration: const Duration(milliseconds: 220),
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
      curve: const Interval(0, 0.6, curve: Curves.easeOut),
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
                      alpha: 0.82 * fade.value,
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
                    padding: const EdgeInsets.fromLTRB(24, 12, 12, 0),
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
                                        12,
                                        8,
                                        10,
                                      ),
                                      child: Text(
                                        title.toUpperCase(),
                                        style: tt.labelSmall?.copyWith(
                                          color: AngkorTheme.textSecondary,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ),
                                    GridView(
                                      gridDelegate:
                                          SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: 3,
                                            mainAxisSpacing: 10,
                                            crossAxisSpacing: 10,
                                            // Room for an icon, two lines of label
                                            // and a value, at the user's text size.
                                            mainAxisExtent: 72 + 50 * textScale,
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

/// Each box rises and settles a moment after the one before it.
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
    final start = (0.08 + index * 0.035).clamp(0.0, 0.6);
    final curve = CurvedAnimation(
      parent: animation,
      curve: Interval(
        start,
        (start + 0.4).clamp(0.0, 1.0),
        curve: Curves.easeOutBack,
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
            offset: Offset(0, 14 * (1 - v)),
            child: Transform.scale(scale: 0.88 + 0.12 * v, child: c),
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

  (IconData, String, String?) _content(BuildContext context) {
    final s = context.s;
    final settings = context.store.settings;
    return switch (widget.feature) {
      Feature.records => (Icons.receipt_long_outlined, s.navRecords, null),
      Feature.stock => (Icons.inventory_2_outlined, s.navStock, null),
      Feature.debts => (Icons.people_alt_outlined, s.navDebts, null),
      Feature.menu => (Icons.restaurant_menu, context.ms.toolTitle, null),
      Feature.report => (Icons.summarize_outlined, s.dailyReport, null),
      Feature.suppliers => (Icons.local_shipping_outlined, s.suppliers, null),
      Feature.shopInfo => (Icons.storefront_outlined, s.shopInfoShort, null),
      Feature.language => (
        Icons.translate,
        s.language,
        settings.isKhmer ? 'ខ្មែរ' : 'English',
      ),
      Feature.exchangeRate => (
        Icons.currency_exchange,
        s.exchangeRate,
        '\$1 = ${Money.khr(settings.khrPerUsd)}',
      ),
      Feature.ai => (Icons.auto_awesome_outlined, s.aiSettingsShort, null),
      Feature.plans => (
        Icons.workspace_premium_outlined,
        s.plans,
        s.planName(settings.plan),
      ),
      Feature.settings => (Icons.settings_outlined, s.settingsTitle, null),
    };
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final (icon, label, value) = _content(context);
    final menu = widget.menu;

    final box = DecoratedBox(
      decoration: BoxDecoration(
        color: AngkorTheme.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AngkorTheme.border, width: 0.6),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A171A18),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
        // Never clips: very large text shrinks to fit the box instead.
        child: LayoutBuilder(
          builder: (context, c) => FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: c.maxWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AngkorTheme.lightGray,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(icon, size: 23, color: AngkorTheme.dark),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: tt.labelMedium?.copyWith(
                      fontSize: 12.5,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: AngkorTheme.dark,
                    ),
                  ),
                  if (value != null)
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: AngkorTheme.textSecondary,
                      ),
                    ),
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
        child: AnimatedScale(
          scale: _down ? 0.94 : 1,
          duration: const Duration(milliseconds: 120),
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
            borderRadius: BorderRadius.circular(11),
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
        side: const BorderSide(color: AngkorTheme.border, width: 0.6),
      ),
      icon: const Icon(Icons.close_rounded, size: 20),
    );
  }
}
