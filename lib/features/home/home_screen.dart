import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app_scope.dart';
import '../../core/i18n/strings.dart';
import '../../core/money.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/motion.dart';
import '../../logic/insights.dart';
import '../../menu/menu_store.dart';
import '../../menu/menu_strings.dart';
import '../../menu/order_alerts.dart';
import '../notifications/notifications_screen.dart';
import '../shell/options_launcher.dart';

/// Soft Quiet Luxury Home screen: clean "KBI Platform" navbar with AI button,
/// Daily work feature-box grid, and a collapsible Shop & settings section that
/// reveals smoothly on tap.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onOpenAssistant,
    this.onOpenAnalytics,
    this.alerts,
    this.menu,
  });

  final VoidCallback onOpenAssistant;
  final VoidCallback? onOpenAnalytics;
  final OrderAlerts? alerts;
  final MenuStore? menu;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  bool _shopExpanded = false;

  late final AnimationController _shopAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    reverseDuration: const Duration(milliseconds: 200),
  );

  late final Animation<double> _sizeCurve = CurvedAnimation(
    parent: _shopAnim,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  late final Animation<double> _fadeCurve = CurvedAnimation(
    parent: _shopAnim,
    curve: const Interval(0.12, 1.0, curve: Curves.easeOut),
    reverseCurve: const Interval(0.0, 0.7, curve: Curves.easeIn),
  );

  late final Animation<Offset> _slideCurve = Tween<Offset>(
    begin: const Offset(0, -0.04),
    end: Offset.zero,
  ).animate(_sizeCurve);

  @override
  void dispose() {
    _shopAnim.dispose();
    super.dispose();
  }

  void _toggleShopSection() {
    HapticFeedback.selectionClick();
    final reduce = MediaQuery.of(context).disableAnimations;
    setState(() => _shopExpanded = !_shopExpanded);
    if (reduce) {
      _shopAnim.value = _shopExpanded ? 1.0 : 0.0;
    } else if (_shopExpanded) {
      _shopAnim.forward();
    } else {
      _shopAnim.reverse();
    }
  }

  void _open(BuildContext context, Feature f) {
    if (f == Feature.analytics && widget.onOpenAnalytics != null) {
      widget.onOpenAnalytics!();
      return;
    }
    openFeature(context, f, menu: widget.menu);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final now = store.now();
    final txns = store.txns;
    final today = Insights.summarize(txns, Period.day(now));
    final month = Insights.summarize(txns, Period.month(now));
    final monthMetrics =
        Insights.metricsForRange(txns, AnalyticsRange.month1m, now);
    final low = Insights.lowStock(store.products);
    final owed = Insights.totalOwed(store.customers);
    final settings = store.settings;
    final shopName = settings.businessName.trim();

    final textScale =
        MediaQuery.textScalerOf(context).scale(14).clamp(14, 26) / 14;
    final isKm = settings.isKhmer;

    return LargeTitleScaffold(
      title: S.platformName,
      hideLargeTitle: true,
      brandHeader: const _HomeBrandHeader(),
      bottomPadding: 36,
      actions: [
        if (widget.alerts != null) _BellButton(alerts: widget.alerts!),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: ElevatedButton.icon(
            key: const Key('nav-ai-btn'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AngkorTheme.dark,
              foregroundColor: AngkorTheme.white,
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: const StadiumBorder(),
              textStyle: tt.labelMedium?.copyWith(
                color: AngkorTheme.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            onPressed: widget.onOpenAssistant,
            icon: const KbiAiIcon(size: 16, color: AngkorTheme.white),
            label: Text(s.navAi),
          ),
        ),
      ],
      children: [
        const SizedBox(height: 8),

        // 1. Daily work — Featured Report card + 6 symmetric feature boxes
        _SectionLabel(s.dailyWork, isKm: isKm),
        const SizedBox(height: 10),
        EntranceFadeSlide(
          delay: const Duration(milliseconds: 20),
          child: _ReportFeatureBanner(
            todayProfitCents: today.profitCents,
            todayCount: today.count,
            onTap: () => _open(context, Feature.report),
          ),
        ),
        const SizedBox(height: 10),
        EntranceFadeSlide(
          delay: const Duration(milliseconds: 45),
          child: _FeatureBoxGrid(
            textScale: textScale,
            isKm: isKm,
            items: [
              _FeatureBoxSpec(
                feature: Feature.records,
                icon: const Icon(
                  LucideIcons.receiptText,
                  size: 20,
                  color: AngkorTheme.dark,
                ),
                label: s.navRecords,
                value: s.recordsCount(txns.length),
              ),
              _FeatureBoxSpec(
                feature: Feature.stock,
                icon: const Icon(
                  LucideIcons.package,
                  size: 20,
                  color: AngkorTheme.dark,
                ),
                label: s.navStock,
                value: low.isNotEmpty
                    ? s.lowStockCount(low.length)
                    : s.productsCount(store.products.length),
                valueColor: low.isNotEmpty
                    ? AngkorTheme.dark
                    : AngkorTheme.textSecondary,
                alertDot: low.isNotEmpty,
              ),
              _FeatureBoxSpec(
                feature: Feature.debts,
                icon: const Icon(
                  LucideIcons.users,
                  size: 20,
                  color: AngkorTheme.dark,
                ),
                label: s.navDebts,
                value: owed > 0 ? Money.usdShort(owed) : s.paidUp,
                valueColor:
                    owed > 0 ? AngkorTheme.dark : AngkorTheme.textSecondary,
              ),
              _FeatureBoxSpec(
                feature: Feature.menu,
                icon: const Icon(
                  LucideIcons.utensils,
                  size: 20,
                  color: AngkorTheme.dark,
                ),
                label: context.ms.toolTitle,
                value: (widget.menu?.openOrders.length ?? 0) > 0
                    ? s.openOrdersCount(widget.menu!.openOrders.length)
                    : s.noOpenOrders,
                badgeMenu: widget.menu,
              ),
              _FeatureBoxSpec(
                feature: Feature.analytics,
                icon: const Icon(
                  LucideIcons.chartNoAxesColumn,
                  size: 20,
                  color: AngkorTheme.dark,
                ),
                label: s.navAnalytics,
                value: month.salesCents == 0
                    ? s.thisMonth
                    : '${s.profitMargin} ${monthMetrics.profitMarginPct.round()}%',
                valueColor: month.profitCents > 0
                    ? AngkorTheme.success
                    : (month.profitCents < 0
                        ? AngkorTheme.error
                        : AngkorTheme.textSecondary),
              ),
              _FeatureBoxSpec(
                feature: Feature.suppliers,
                icon: const Icon(
                  LucideIcons.truck,
                  size: 20,
                  color: AngkorTheme.dark,
                ),
                label: s.suppliers,
                value: s.suppliersCount(store.suppliers.length),
              ),
            ],
            onTapFeature: (f) => _open(context, f),
          ),
        ),
        const SizedBox(height: 20),

        // 2. Collapsible Shop & settings section (hidden until arrow clicked)
        _CollapsibleShopHeader(
          title: s.shopAndSettings,
          expanded: _shopExpanded,
          onToggle: _toggleShopSection,
        ),
        AnimatedBuilder(
          animation: _shopAnim,
          builder: (context, child) {
            if (_shopAnim.isDismissed) return const SizedBox.shrink();
            return ClipRect(
              child: SizeTransition(
                sizeFactor: _sizeCurve,
                alignment: Alignment.topCenter,
                child: FadeTransition(
                  opacity: _fadeCurve,
                  child: SlideTransition(
                    position: _slideCurve,
                    child: child,
                  ),
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _FeatureBoxGrid(
              textScale: textScale,
              isKm: isKm,
              items: [
                _FeatureBoxSpec(
                  feature: Feature.shopInfo,
                  icon: const Icon(
                    LucideIcons.store,
                    size: 20,
                    color: AngkorTheme.dark,
                  ),
                  label: s.shopInfoShort,
                  value: shopName.isNotEmpty ? shopName : s.customizeShop,
                ),
                _FeatureBoxSpec(
                  feature: Feature.language,
                  icon: const Icon(
                    LucideIcons.languages,
                    size: 20,
                    color: AngkorTheme.dark,
                  ),
                  label: s.language,
                  value: settings.isKhmer ? 'ខ្មែរ' : 'English',
                ),
                _FeatureBoxSpec(
                  feature: Feature.exchangeRate,
                  icon: const Icon(
                    LucideIcons.arrowLeftRight,
                    size: 20,
                    color: AngkorTheme.dark,
                  ),
                  label: s.exchangeRate,
                  value: '\$1 = ${Money.khr(settings.khrPerUsd)}',
                ),
                _FeatureBoxSpec(
                  feature: Feature.ai,
                  icon: const KbiAiIcon(size: 20, color: AngkorTheme.dark),
                  label: s.aiSettingsShort,
                  value: s.configureAi,
                ),
                _FeatureBoxSpec(
                  feature: Feature.plans,
                  icon: const Icon(
                    LucideIcons.crown,
                    size: 20,
                    color: AngkorTheme.dark,
                  ),
                  label: s.plans,
                  value: s.planName(settings.plan),
                ),
                _FeatureBoxSpec(
                  feature: Feature.settings,
                  icon: const Icon(
                    LucideIcons.settings,
                    size: 20,
                    color: AngkorTheme.dark,
                  ),
                  label: s.settingsTitle,
                  value: s.appPreferences,
                ),
              ],
              onTapFeature: (f) => _open(context, f),
            ),
          ),
        ),
      ],
    );
  }
}

/// Interactive toggle bar for the collapsible Shop & settings section.
class _CollapsibleShopHeader extends StatefulWidget {
  const _CollapsibleShopHeader({
    required this.title,
    required this.expanded,
    required this.onToggle,
  });

  final String title;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  State<_CollapsibleShopHeader> createState() => _CollapsibleShopHeaderState();
}

class _CollapsibleShopHeaderState extends State<_CollapsibleShopHeader> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final reduce = MediaQuery.of(context).disableAnimations;

    return Semantics(
      button: true,
      toggled: widget.expanded,
      label: widget.title,
      excludeSemantics: true,
      child: GestureDetector(
        key: const Key('shop-settings-toggle'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onToggle,
        child: AnimatedContainer(
          duration: reduce ? Duration.zero : const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: _pressed ? AngkorTheme.surfaceSubtle : AngkorTheme.white,
            borderRadius: BorderRadius.circular(AngkorTheme.radiusMedium),
            border: Border.all(
              color: _pressed
                  ? AngkorTheme.boxBorderStrong
                  : AngkorTheme.boxBorder,
              width: AngkorTheme.cardBorderWidth,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AngkorTheme.surfaceSubtle,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  LucideIcons.slidersHorizontal,
                  size: 18,
                  color: AngkorTheme.dark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.titleSmall?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AngkorTheme.dark,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: AngkorTheme.surfaceSubtle,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: AnimatedRotation(
                  turns: widget.expanded ? 0.5 : 0.0,
                  duration: reduce
                      ? Duration.zero
                      : const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  child: const Icon(
                    LucideIcons.chevronDown,
                    size: 18,
                    color: AngkorTheme.dark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Calm section eyebrow label.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.title, {required this.isKm});
  final String title;
  final bool isKm;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Semantics(
        header: true,
        child: Text(
          isKm ? title : title.toUpperCase(),
          style: tt.labelMedium?.copyWith(
            fontSize: isKm ? 13 : 11.5,
            fontWeight: FontWeight.w600,
            letterSpacing: isKm ? 0 : 0.7,
            color: AngkorTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// Full-width featured Report card with soft 0.75px hairline and borderless
/// inner tonal icon (no NEW badge).
class _ReportFeatureBanner extends StatefulWidget {
  const _ReportFeatureBanner({
    required this.todayProfitCents,
    required this.todayCount,
    required this.onTap,
  });

  final int todayProfitCents;
  final int todayCount;
  final VoidCallback onTap;

  @override
  State<_ReportFeatureBanner> createState() => _ReportFeatureBannerState();
}

class _ReportFeatureBannerState extends State<_ReportFeatureBanner> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final reduce = MediaQuery.of(context).disableAnimations;
    final p = widget.todayProfitCents;
    final valueText = p > 0
        ? '+${Money.usd(p)}'
        : (p < 0 ? '−${Money.usd(-p)}' : Money.usd(0));
    final valueColor = p > 0
        ? AngkorTheme.success
        : (p < 0 ? AngkorTheme.error : AngkorTheme.dark);

    return Semantics(
      button: true,
      label: '${s.reportTitle}, ${s.reportSubtitle}, ${s.today} $valueText',
      excludeSemantics: true,
      child: GestureDetector(
        key: const Key('feature-box-report'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onTap();
        },
        child: AnimatedContainer(
          duration: reduce ? Duration.zero : const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: _pressed ? AngkorTheme.surfaceSubtle : AngkorTheme.white,
            borderRadius: BorderRadius.circular(AngkorTheme.radiusMedium),
            border: Border.all(
              color: _pressed
                  ? AngkorTheme.boxBorderStrong
                  : AngkorTheme.boxBorder,
              width: AngkorTheme.cardBorderWidth,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AngkorTheme.surfaceSubtle,
                  borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  LucideIcons.fileChartColumn,
                  size: 21,
                  color: AngkorTheme.dark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      s.reportTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.titleMedium?.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AngkorTheme.dark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.reportSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodySmall?.copyWith(
                        fontSize: 12.5,
                        color: AngkorTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    valueText,
                    style: tt.titleSmall?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: valueColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.todayCount > 0 ? s.today : s.recordsCount(0),
                        style: tt.labelSmall?.copyWith(
                          fontSize: 11,
                          color: AngkorTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        LucideIcons.chevronRight,
                        size: 14,
                        color: AngkorTheme.gray,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureBoxSpec {
  const _FeatureBoxSpec({
    required this.feature,
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor = AngkorTheme.textSecondary,
    this.alertDot = false,
    this.badgeMenu,
  });

  final Feature feature;
  final Widget icon;
  final String label;
  final String value;
  final Color valueColor;
  final bool alertDot;
  final MenuStore? badgeMenu;
}

class _FeatureBoxGrid extends StatelessWidget {
  const _FeatureBoxGrid({
    required this.items,
    required this.textScale,
    required this.isKm,
    required this.onTapFeature,
  });

  final List<_FeatureBoxSpec> items;
  final double textScale;
  final bool isKm;
  final ValueChanged<Feature> onTapFeature;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 520 ? 3 : 2;
        final extent = (isKm ? 96.0 : 88.0) + 34.0 * textScale;
        return GridView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: extent,
          ),
          itemBuilder: (context, i) {
            final item = items[i];
            return _QuietFeatureBox(
              key: Key('feature-box-${item.feature.name}'),
              spec: item,
              onTap: () => onTapFeature(item.feature),
            );
          },
        );
      },
    );
  }
}

/// Soft Quiet Luxury feature box: ultra-thin 0.75px mist outer hairline,
/// borderless tonal icon pill, live metric caption, and jitter-free press fill.
class _QuietFeatureBox extends StatefulWidget {
  const _QuietFeatureBox({
    super.key,
    required this.spec,
    required this.onTap,
  });

  final _FeatureBoxSpec spec;
  final VoidCallback onTap;

  @override
  State<_QuietFeatureBox> createState() => _QuietFeatureBoxState();
}

class _QuietFeatureBoxState extends State<_QuietFeatureBox> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final reduce = MediaQuery.of(context).disableAnimations;
    final spec = widget.spec;
    final badgeMenu = spec.badgeMenu;

    return Semantics(
      button: true,
      label: '${spec.label}, ${spec.value}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onTap();
        },
        child: AnimatedContainer(
          duration: reduce ? Duration.zero : const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _pressed ? AngkorTheme.surfaceSubtle : AngkorTheme.white,
            borderRadius: BorderRadius.circular(AngkorTheme.radiusMedium),
            border: Border.all(
              color: _pressed
                  ? AngkorTheme.boxBorderStrong
                  : AngkorTheme.boxBorder,
              width: AngkorTheme.cardBorderWidth,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AngkorTheme.surfaceSubtle,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    alignment: Alignment.center,
                    child: spec.icon,
                  ),
                  const Spacer(),
                  if (badgeMenu != null)
                    _OrderCountBadge(menu: badgeMenu)
                  else if (spec.alertDot)
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AngkorTheme.warning,
                        shape: BoxShape.circle,
                      ),
                    )
                  else
                    const Icon(
                      LucideIcons.arrowUpRight,
                      size: 16,
                      color: AngkorTheme.gray,
                    ),
                ],
              ),
              const Spacer(),
              Text(
                spec.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.titleSmall?.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AngkorTheme.dark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                spec.value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.bodySmall?.copyWith(
                  fontSize: 12,
                  fontWeight: spec.valueColor != AngkorTheme.textSecondary
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color: spec.valueColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderCountBadge extends StatelessWidget {
  const _OrderCountBadge({required this.menu});
  final MenuStore menu;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: menu,
      builder: (context, _) {
        final n = menu.newOrderCount;
        if (n == 0) {
          return const Icon(
            LucideIcons.arrowUpRight,
            size: 16,
            color: AngkorTheme.gray,
          );
        }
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

/// Clean frameless KBI logo mark + "KBI Platform" (no business name subtitle).
class _HomeBrandHeader extends StatelessWidget {
  const _HomeBrandHeader();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: S.platformName,
      container: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 38,
            height: 34,
            child: Image.asset(
              'assets/images/app_logo.png',
              fit: BoxFit.contain,
              color: AngkorTheme.lightGray,
              colorBlendMode: BlendMode.multiply,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const Center(
                child: KbiAiIcon(size: 24, color: AngkorTheme.dark),
              ),
            ),
          ),
          const SizedBox(width: 10),
          const Flexible(
            child: Text(
              S.platformName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AngkorTheme.fontEnglish,
                fontFamilyFallback: AngkorTheme.fontFallbackEn,
                fontSize: 17,
                fontWeight: FontWeight.w700,
                height: 1.15,
                letterSpacing: -0.35,
                color: AngkorTheme.dark,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bell with the number of customer orders not seen yet.
class _BellButton extends StatelessWidget {
  const _BellButton({required this.alerts});
  final OrderAlerts alerts;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return ListenableBuilder(
      listenable: alerts,
      builder: (context, _) {
        final n = alerts.unreadCount;
        return IconButton(
          tooltip: n > 0 ? s.unreadNotifications(n) : s.notifications,
          onPressed: () => openNotifications(context, alerts),
          icon: Badge(
            isLabelVisible: n > 0,
            backgroundColor: AngkorTheme.warning,
            label: Text(n > 9 ? '9+' : '$n'),
            child: const Icon(LucideIcons.bell, size: 20),
          ),
        );
      },
    );
  }
}
