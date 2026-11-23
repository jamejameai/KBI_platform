import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app_scope.dart';
import '../../core/i18n/strings.dart';
import '../../core/money.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/motion.dart';
import '../../data/models.dart';
import '../../logic/insights.dart';
import '../../menu/menu_store.dart';
import '../../menu/order_alerts.dart';
import '../analytics/analytics_charts.dart';
import '../more/shop_info_screen.dart';
import '../notifications/notifications_screen.dart';
import '../record/record_sheet.dart';
import '../records/txn_detail_sheet.dart';
import '../shell/options_launcher.dart';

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

class _HomeScreenState extends State<HomeScreen> {
  /// false = Today (default), true = This Month
  bool _heroMonthMode = false;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final now = store.now();
    final txns = store.txns;
    final today = Insights.summarize(txns, Period.day(now));
    final month = Insights.summarize(txns, Period.month(now));
    final weekMetrics =
        Insights.metricsForRange(txns, AnalyticsRange.week7d, now);
    final monthMetrics =
        Insights.metricsForRange(txns, AnalyticsRange.month1m, now);
    final chartSeries = Insights.series(
      txns,
      _heroMonthMode ? AnalyticsRange.month1m : AnalyticsRange.week7d,
      now,
    );
    final inv = Insights.inventoryValue(store.products);
    final low = Insights.lowStock(store.products);
    final owed = Insights.totalOwed(store.customers);
    final debtors = Insights.debtors(store.customers);
    final tips = Insights.tips(
      txns: txns,
      products: store.products,
      customers: store.customers,
      now: now,
    );
    final settings = store.settings;

    return LargeTitleScaffold(
      title: s.ownerShopTitle(settings.businessName),
      hideLargeTitle: true,
      brandHeader: const _HomeBrandHeader(),
      bottomPadding: 36,
      actions: [
        if (widget.alerts != null) _BellButton(alerts: widget.alerts!),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: ElevatedButton.icon(
            key: const Key('nav-record-btn'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AngkorTheme.dark,
              foregroundColor: AngkorTheme.white,
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: const StadiumBorder(),
              textStyle: tt.labelMedium?.copyWith(
                color: AngkorTheme.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            onPressed: () => showRecordSheet(context),
            icon: const Icon(LucideIcons.plus, size: 16),
            label: Text(s.record),
          ),
        ),
      ],
      children: [
        // 1. Quiet Shop Profile Strip (banner, logo, Owner : Shop, Edit)
        EntranceFadeSlide(
          child: _ShopHeroCard(
            settings: settings,
            dateLabel: s.fullDate(now),
            onEdit: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ShopInfoScreen()),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. Deep-ink Hero Card with subtle Angkor Wat silhouette
        //    + spline chart + 3-column white KPI strip.
        EntranceFadeSlide(
          delay: const Duration(milliseconds: 30),
          child: _HeroAnalyticsCard(
            summary: _heroMonthMode ? month : today,
            monthMode: _heroMonthMode,
            deltaPct: _heroMonthMode
                ? monthMetrics.profitDeltaPct
                : weekMetrics.profitDeltaPct,
            marginPct: _heroMonthMode
                ? monthMetrics.profitMarginPct
                : (today.salesCents == 0
                    ? 0.0
                    : (today.profitCents * 100.0) / today.salesCents),
            series: chartSeries,
            khrPerUsd: settings.khrPerUsd,
            onToggleMode: (isMonth) {
              HapticFeedback.selectionClick();
              setState(() => _heroMonthMode = isMonth);
            },
            onOpenAnalytics: widget.onOpenAnalytics ??
                () => openFeature(context, Feature.analytics, menu: widget.menu),
          ),
        ),

        if (txns.isEmpty) ...[
          const SizedBox(height: 12),
          EntranceFadeSlide(
            delay: const Duration(milliseconds: 50),
            child: AppCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.emptyHomeTitle, style: tt.titleLarge),
                  const SizedBox(height: 6),
                  Text(s.emptyHomeBody, style: tt.bodyMedium),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                        ),
                        onPressed: () => showRecordSheet(context),
                        child: Text(s.record),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: TextButton(
                          onPressed: () => context.storeRead.loadSampleData(),
                          child: Text(s.trySample),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],

        // 3. Quick Access 4-Action Strip (neutral ink icons, no coloured bubbles)
        SectionTitle(s.quickActions),
        EntranceFadeSlide(
          delay: const Duration(milliseconds: 60),
          child: _QuickActionsRow(
            recordsCount: txns.length,
            stockCount: store.products.length,
            lowStockCount: low.length,
            owedCents: owed,
            menu: widget.menu,
          ),
        ),

        // 4. Business Health Cards (Monthly / Stock / Debts)
        SectionTitle(
          s.watchlists,
          action: s.navAnalytics,
          onAction: widget.onOpenAnalytics ??
              () => openFeature(context, Feature.analytics, menu: widget.menu),
        ),
        EntranceFadeSlide(
          delay: const Duration(milliseconds: 80),
          child: SizedBox(
            height: 124,
            child: ListView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              children: [
                _HealthScrollCard(
                  icon: LucideIcons.chartNoAxesColumn,
                  title: s.thisMonth,
                  value: month.profitCents >= 0
                      ? Money.usdShort(month.profitCents)
                      : '−${Money.usdShort(-month.profitCents)}',
                  caption:
                      '${s.profitMargin} ${monthMetrics.profitMarginPct.round()}%',
                  progress: month.salesCents == 0
                      ? 0
                      : (monthMetrics.profitMarginPct.abs() / 100)
                          .clamp(0.0, 1.0),
                  onTap: widget.onOpenAnalytics ??
                      () => openFeature(
                            context,
                            Feature.analytics,
                            menu: widget.menu,
                          ),
                ),
                const SizedBox(width: 10),
                _HealthScrollCard(
                  icon: LucideIcons.package,
                  title: s.stockValue,
                  value: Money.usdShort(inv.retailValueCents),
                  caption: low.isNotEmpty
                      ? s.lowStockCount(low.length)
                      : s.productsCount(inv.productCount),
                  progress: inv.productCount == 0
                      ? 0
                      : ((inv.productCount - low.length) / inv.productCount)
                          .clamp(0.0, 1.0),
                  showLowDot: low.isNotEmpty,
                  onTap: () => openFeature(context, Feature.stock),
                ),
                const SizedBox(width: 10),
                _HealthScrollCard(
                  icon: LucideIcons.users,
                  title: s.receivables,
                  value: Money.usdShort(owed),
                  caption: s.debtorsCount(debtors.length),
                  progress: owed > 0 ? 0.65 : 1.0,
                  onTap: () => openFeature(context, Feature.debts),
                ),
              ],
            ),
          ),
        ),

        // 5. Angkor Intelligence Smart Insights Card
        SectionTitle(
          s.aiTips,
          action: s.navAi,
          onAction: widget.onOpenAssistant,
        ),
        EntranceFadeSlide(
          delay: const Duration(milliseconds: 100),
          child: GroupSection(
            dividerIndent: 50,
            children: [
              for (var i = 0; i < tips.take(3).length; i++)
                InkWell(
                  onTap: widget.onOpenAssistant,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (i == 0)
                          const KbiAiIcon(size: 20, color: AngkorTheme.dark)
                        else
                          const Icon(
                            LucideIcons.info,
                            size: 20,
                            color: AngkorTheme.textSecondary,
                          ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            s.tipText(tips[i]),
                            style: tt.bodyLarge?.copyWith(fontSize: 15),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),

        // 6. Recent Records Card
        if (txns.isNotEmpty) ...[
          SectionTitle(
            s.recentRecords,
            action: s.seeAll,
            onAction: () => openFeature(context, Feature.records),
          ),
          EntranceFadeSlide(
            delay: const Duration(milliseconds: 120),
            child: GroupSection(
              dividerIndent: 50,
              children: [
                for (final t in txns.take(5))
                  TxnTile(
                    txn: t,
                    showDate: true,
                    onTap: () => showTxnDetail(context, t),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Quietly luxurious deep-ink Hero Card with subtle Angkor Wat temple
/// watermark, interactive spline curve, and white 3-stat bar.
class _HeroAnalyticsCard extends StatelessWidget {
  const _HeroAnalyticsCard({
    required this.summary,
    required this.monthMode,
    required this.deltaPct,
    required this.marginPct,
    required this.series,
    required this.khrPerUsd,
    required this.onToggleMode,
    this.onOpenAnalytics,
  });

  final Summary summary;
  final bool monthMode;
  final double? deltaPct;
  final double marginPct;
  final List<ChartPoint> series;
  final int khrPerUsd;
  final ValueChanged<bool> onToggleMode;
  final VoidCallback? onOpenAnalytics;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final p = summary.profitCents;
    final title = monthMode
        ? (p >= 0
            ? '${s.thisMonth} · ${s.profit}'
            : '${s.thisMonth} · ${s.loss}')
        : (p >= 0 ? s.todayProfit : s.todayLoss);
    final amountText = p >= 0 ? Money.usd(p) : '−${Money.usd(-p)}';

    return Semantics(
      container: true,
      label:
          '$title $amountText. ${s.sales} ${Money.usd(summary.salesCents)}. ${s.expenses} ${Money.usd(summary.expenseCents)}.',
      child: Container(
        decoration: BoxDecoration(
          color: AngkorTheme.dark,
          borderRadius: BorderRadius.circular(AngkorTheme.radiusXL),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            const Positioned(
              right: -12,
              top: 52,
              child: AngkorTempleSilhouette(
                width: 248,
                opacity: 0.18,
                tint: AngkorTheme.white,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: tt.labelMedium?.copyWith(
                            color: AngkorTheme.white.withValues(alpha: 0.72),
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          color: AngkorTheme.white.withValues(alpha: 0.12),
                          borderRadius:
                              BorderRadius.circular(AngkorTheme.radiusSmall),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _HeroPeriodChip(
                              label: s.today,
                              active: !monthMode,
                              onTap: () => onToggleMode(false),
                            ),
                            _HeroPeriodChip(
                              label: s.thisMonth,
                              active: monthMode,
                              onTap: () => onToggleMode(true),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: AnimatedAmount(
                                cents: p,
                                style: tt.displayMedium?.copyWith(
                                  fontSize: 34,
                                  color: AngkorTheme.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '≈ ${Money.khr(Money.centsToKhr(p.abs(), khrPerUsd))}',
                              style: tt.bodySmall?.copyWith(
                                color:
                                    AngkorTheme.white.withValues(alpha: 0.68),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (deltaPct != null)
                        TrendPill(percent: deltaPct!, onDark: true),
                    ],
                  ),
                  const SizedBox(height: 8),
                  InteractiveSplineChart(
                    points: series,
                    metric: ChartMetric.sales,
                    onDark: true,
                    height: 98,
                    showAxisLabels: true,
                    labelBuilder: (pt) => monthMode
                        ? s.shortDate(pt.date)
                        : s.weekdayShort(pt.date),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AngkorTheme.white,
                      borderRadius:
                          BorderRadius.circular(AngkorTheme.radiusSmall),
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          Expanded(
                            child: _HeroMiniStat(
                              label: s.sales,
                              value: summary.salesCents == 0
                                  ? Money.usdShort(0)
                                  : '+${Money.usdShort(summary.salesCents)}',
                              color: summary.salesCents == 0
                                  ? AngkorTheme.dark
                                  : AngkorTheme.success,
                            ),
                          ),
                          const VerticalDivider(
                            width: 12,
                            thickness: 0.6,
                            color: AngkorTheme.border,
                          ),
                          Expanded(
                            child: _HeroMiniStat(
                              label: s.expenses,
                              value: summary.expenseCents == 0
                                  ? Money.usdShort(0)
                                  : '−${Money.usdShort(summary.expenseCents)}',
                              color: AngkorTheme.dark,
                            ),
                          ),
                          const VerticalDivider(
                            width: 12,
                            thickness: 0.6,
                            color: AngkorTheme.border,
                          ),
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: onOpenAnalytics,
                              child: _HeroMiniStat(
                                label: s.profitMargin,
                                value: '${marginPct.round()}%',
                                color: marginPct >= 0
                                    ? AngkorTheme.dark
                                    : AngkorTheme.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroPeriodChip extends StatelessWidget {
  const _HeroPeriodChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? AngkorTheme.white : Colors.transparent,
          borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w700 : FontWeight.w400,
            color: active
                ? AngkorTheme.dark
                : AngkorTheme.white.withValues(alpha: 0.8),
          ),
        ),
      ),
    );
  }
}

class _HeroMiniStat extends StatelessWidget {
  const _HeroMiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: tt.labelSmall?.copyWith(fontSize: 11),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: tt.titleSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow({
    required this.recordsCount,
    required this.stockCount,
    required this.lowStockCount,
    required this.owedCents,
    this.menu,
  });

  final int recordsCount;
  final int stockCount;
  final int lowStockCount;
  final int owedCents;
  final MenuStore? menu;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Row(
      children: [
        Expanded(
          child: _QuickActionTile(
            icon: LucideIcons.receiptText,
            label: s.navRecords,
            sub: '$recordsCount',
            onTap: () => openFeature(context, Feature.records),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _QuickActionTile(
            icon: LucideIcons.package,
            label: s.navStock,
            sub: '$stockCount',
            alertDot: lowStockCount > 0,
            onTap: () => openFeature(context, Feature.stock),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _QuickActionTile(
            icon: LucideIcons.utensils,
            label: 'QR Menu',
            sub: menu == null ? 'POS' : '${menu!.openOrders.length}',
            alertDot: (menu?.newOrderCount ?? 0) > 0,
            onTap: () => openFeature(context, Feature.menu),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _QuickActionTile(
            icon: LucideIcons.users,
            label: s.navDebts,
            sub: Money.usdShort(owedCents),
            onTap: () => openFeature(context, Feature.debts),
          ),
        ),
      ],
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.sub,
    required this.onTap,
    this.alertDot = false,
  });

  final IconData icon;
  final String label;
  final String sub;
  final VoidCallback onTap;
  final bool alertDot;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return PressableScale(
      onTap: onTap,
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: AngkorTheme.dark),
                const SizedBox(height: 8),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: tt.labelMedium?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AngkorTheme.dark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.labelSmall?.copyWith(fontSize: 10.5),
                ),
              ],
            ),
            if (alertDot)
              Positioned(
                top: -2,
                right: 2,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: AngkorTheme.warning,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HealthScrollCard extends StatelessWidget {
  const _HealthScrollCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.caption,
    required this.progress,
    this.showLowDot = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final String caption;
  final double progress;
  final bool showLowDot;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return SizedBox(
      width: 172,
      child: PressableScale(
        onTap: onTap,
        child: AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 20, color: AngkorTheme.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.labelMedium?.copyWith(
                        fontSize: 12,
                        color: AngkorTheme.textSecondary,
                      ),
                    ),
                  ),
                  if (showLowDot)
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: AngkorTheme.warning,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
              const Spacer(),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style:
                      tt.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
                child: LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  minHeight: 4,
                  backgroundColor: AngkorTheme.lightGray,
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(AngkorTheme.dark),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.labelSmall?.copyWith(fontSize: 10.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shop hero card: optional cover banner, rounded brand logo, `Owner : <Shop>`,
/// shop details, and quick Edit button.
class _ShopHeroCard extends StatelessWidget {
  const _ShopHeroCard({
    required this.settings,
    required this.dateLabel,
    required this.onEdit,
  });

  final BusinessSettings settings;
  final String dateLabel;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final meta = [
      if (settings.ownerName.isNotEmpty) settings.ownerName,
      if (settings.businessType.isNotEmpty) settings.businessType,
      if (settings.shopHours.isNotEmpty) settings.shopHours,
    ].join(' · ');
    final contact = [
      if (settings.shopPhone.isNotEmpty) settings.shopPhone,
      if (settings.shopAddress.isNotEmpty) settings.shopAddress,
    ].join(' · ');

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (settings.shopBannerFile != null) ...[
            ShopBannerImage(file: settings.shopBannerFile, height: 108),
            const Divider(height: 1),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ShopLogoAvatar(
                  file: settings.shopLogoFile,
                  shopName: settings.businessName,
                  size: 48,
                  radius: AngkorTheme.radiusSmall,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          s.ownerShopTitle(settings.businessName),
                          style: tt.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(dateLabel, style: tt.bodySmall),
                      if (meta.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          meta,
                          style:
                              tt.bodySmall?.copyWith(color: AngkorTheme.dark),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      if (contact.isNotEmpty) ...[
                        const SizedBox(height: 1),
                        Text(
                          contact,
                          style: tt.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: s.editShop,
                  icon: const Icon(
                    LucideIcons.pencil,
                    size: 20,
                    color: AngkorTheme.textSecondary,
                  ),
                  onPressed: onEdit,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Brand mark + "Kampuchea Business Intelligence" in the Home header.
class _HomeBrandHeader extends StatelessWidget {
  const _HomeBrandHeader();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: S.fullAppName,
      container: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AngkorTheme.white,
              borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset(
              'assets/images/app_logo.png',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const Center(
                child: Text(
                  S.brand,
                  style: TextStyle(
                    fontFamily: AngkorTheme.fontEnglish,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AngkorTheme.dark,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                S.fullAppName,
                maxLines: 1,
                style: const TextStyle(
                  fontFamily: AngkorTheme.fontEnglish,
                  fontFamilyFallback: AngkorTheme.fontFallbackEn,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.25,
                  color: AngkorTheme.dark,
                  leadingDistribution: TextLeadingDistribution.even,
                ),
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
