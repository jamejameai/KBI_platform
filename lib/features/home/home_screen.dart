import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/i18n/strings.dart';
import '../../core/money.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../logic/insights.dart';
import '../more/shop_info_screen.dart';
import '../record/record_sheet.dart';
import '../records/txn_detail_sheet.dart';
import '../../menu/order_alerts.dart';
import '../notifications/notifications_screen.dart';
import '../shell/options_launcher.dart';
import 'week_chart.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onOpenAssistant, this.alerts});
  final VoidCallback onOpenAssistant;

  /// Customer-order inbox; the bell appears once it has loaded.
  final OrderAlerts? alerts;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final now = store.now();
    final txns = store.txns;
    final today = Insights.summarize(txns, Period.day(now));
    final month = Insights.summarize(txns, Period.month(now));
    final low = Insights.lowStock(store.products);
    final owed = Insights.totalOwed(store.customers);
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
      bottomPadding: 96,
      actions: [
        if (alerts != null) _BellButton(alerts: alerts!),
      ],
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'record-home',
        onPressed: () => showRecordSheet(context),
        icon: const Icon(Icons.add_rounded),
        label: Text(s.record),
      ),
      children: [
        _ShopHeroCard(
          settings: settings,
          dateLabel: s.fullDate(now),
          onEdit: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ShopInfoScreen()),
          ),
        ),
        const SizedBox(height: 12),
        _TodayCard(summary: today),
        if (txns.isEmpty) ...[
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.emptyHomeTitle, style: tt.titleLarge),
                const SizedBox(height: 6),
                Text(s.emptyHomeBody, style: tt.bodyMedium),
                const SizedBox(height: 16),
                Row(children: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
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
                ]),
              ],
            ),
          ),
        ],
        SectionTitle(s.thisMonth),
        StatsCard(stats: [
          StatTile(
            label: s.sales,
            value: Money.usdShort(month.salesCents),
            valueColor: AngkorTheme.success,
          ),
          StatTile(
              label: s.expenses, value: Money.usdShort(month.expenseCents)),
          StatTile(
            label: month.profitCents >= 0 ? s.profit : s.loss,
            value: Money.usdShort(month.profitCents),
            valueColor:
                month.profitCents >= 0 ? AngkorTheme.dark : AngkorTheme.error,
          ),
        ]),
        SectionTitle(s.last7Days),
        AppCard(child: WeekChart(days: Insights.lastDays(txns, now))),
        if (low.isNotEmpty || owed > 0) ...[
          const SizedBox(height: 16),
          GroupSection(
            dividerIndent: 56,
            children: [
              if (low.isNotEmpty)
                RowTile(
                  icon: Icons.inventory_2_outlined,
                  title: s.lowStockCount(low.length),
                  onTap: () => openFeature(context, Feature.stock),
                  trailing: const _Dot(),
                ),
              if (owed > 0)
                RowTile(
                  icon: Icons.people_alt_outlined,
                  title: s.owedTotal(Money.usd(owed)),
                  onTap: () => openFeature(context, Feature.debts),
                ),
            ],
          ),
        ],
        SectionTitle(
          s.aiTips,
          action: s.navAi,
          onAction: onOpenAssistant,
        ),
        GroupSection(
          dividerIndent: 48,
          children: [
            for (final tip in tips.take(3))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        tip.isWarning
                            ? Icons.error_outline
                            : Icons.lightbulb_outline,
                        size: 20,
                        color: tip.isWarning
                            ? AngkorTheme.warning
                            : AngkorTheme.gray,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(s.tipText(tip),
                          style: tt.bodyLarge?.copyWith(fontSize: 15)),
                    ),
                  ],
                ),
              ),
          ],
        ),
        if (txns.isNotEmpty) ...[
          SectionTitle(
            s.recentRecords,
            action: s.seeAll,
            onAction: () => openFeature(context, Feature.records),
          ),
          GroupSection(
            children: [
              for (final t in txns.take(5))
                TxnTile(
                  txn: t,
                  showDate: true,
                  onTap: () => showTxnDetail(context, t),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Today at a glance: one big number, two small ones. No colour block.
class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.summary});
  final Summary summary;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final rate = context.store.settings.khrPerUsd;
    final p = summary.profitCents;
    final label = p >= 0 ? s.todayProfit : s.todayLoss;
    final amount = p >= 0 ? Money.usd(p) : '−${Money.usd(-p)}';
    return Semantics(
      container: true,
      label:
          '$label $amount. ${s.sales} ${Money.usd(summary.salesCents)}. ${s.expenses} ${Money.usd(summary.expenseCents)}.',
      excludeSemantics: true,
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: tt.bodyMedium),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                amount,
                style: tt.displayLarge?.copyWith(
                    color: p >= 0 ? AngkorTheme.dark : AngkorTheme.error),
              ),
            ),
            Text('≈ ${Money.khr(Money.centsToKhr(p.abs(), rate))}',
                style: tt.bodySmall),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),
            Row(
              children: [
                // A sign only when there is an amount: "$0.00", not "−$0.00".
                Expanded(
                  child: StatTile(
                    label: s.sales,
                    value: summary.salesCents == 0
                        ? Money.usd(0)
                        : '+${Money.usd(summary.salesCents)}',
                    valueColor: summary.salesCents == 0
                        ? AngkorTheme.dark
                        : AngkorTheme.success,
                  ),
                ),
                Expanded(
                  child: StatTile(
                    label: s.expenses,
                    value: summary.expenseCents == 0
                        ? Money.usd(0)
                        : '−${Money.usd(summary.expenseCents)}',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Small orange dot = "needs attention". Always paired with text.
class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
            color: AngkorTheme.warning, shape: BoxShape.circle),
      ),
      const SizedBox(width: 8),
      const Icon(Icons.chevron_right, color: AngkorTheme.gray, size: 22),
    ]);
  }
}

/// Shop hero card: optional cover banner, rounded brand logo, `Owner : <Shop>`,
/// shop details (owner/type/hours/phone/address), and quick Edit button.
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
            ShopBannerImage(file: settings.shopBannerFile, height: 112),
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
                  size: 52,
                  radius: 12,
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
                          style: tt.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(dateLabel, style: tt.bodySmall),
                      if (meta.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          meta,
                          style: tt.bodySmall?.copyWith(color: AngkorTheme.dark),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      if (contact.isNotEmpty) ...[
                        const SizedBox(height: 2),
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
                  icon: const Icon(Icons.edit_outlined,
                      size: 20, color: AngkorTheme.textSecondary),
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
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AngkorTheme.white,
              borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
              border: Border.all(color: AngkorTheme.border, width: 0.8),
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
            child: Icon(n > 0
                ? Icons.notifications_rounded
                : Icons.notifications_none_rounded),
          ),
        );
      },
    );
  }
}
