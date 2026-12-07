import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app_scope.dart';
import '../../data/models.dart';
import '../i18n/strings.dart';
import '../money.dart';
import '../services/product_photos.dart';
import '../services/shop_photos.dart';
import '../theme/angkor_theme.dart';

/// Money in is green with "+", money out stays ink with "−".
/// The sign always carries the meaning; colour is only a hint.
Color moneyColor(TxnType t) =>
    t == TxnType.sale ? AngkorTheme.success : AngkorTheme.dark;

String signedAmount(Txn t) =>
    '${t.isSale ? '+' : '−'}${Money.usd(t.amountCents)}';

bool get _isApple =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

/// Official KBI AI mark: three Angkor temple towers with a small intelligence
/// node above, drawn in Lucide style (24px grid, 2px stroke, round caps).
/// Source: `kbi/resources/svg/lucide/angkor-ai.svg`.
class KbiAiIcon extends StatelessWidget {
  const KbiAiIcon({
    super.key,
    this.size = 20,
    this.color,
  });

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        color ?? IconTheme.of(context).color ?? AngkorTheme.dark;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _KbiAiIconPainter(effectiveColor),
      ),
    );
  }
}

class _KbiAiIconPainter extends CustomPainter {
  const _KbiAiIconPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // <circle cx="12" cy="2.75" r="1" />
    canvas.drawCircle(Offset(12.0 * s, 2.75 * s), 1.0 * s, paint);

    final path = Path()
      // <path d="M8.25 20C7.8 15.4 9.2 11 12 6.5c2.8 4.5 4.2 8.9 3.75 13.5" />
      ..moveTo(8.25 * s, 20.0 * s)
      ..cubicTo(
          7.8 * s, 15.4 * s, 9.2 * s, 11.0 * s, 12.0 * s, 6.5 * s)
      ..cubicTo(
          14.8 * s, 11.0 * s, 16.2 * s, 15.4 * s, 15.75 * s, 20.0 * s)
      // <path d="M9.4 15.5h5.2" />
      ..moveTo(9.4 * s, 15.5 * s)
      ..lineTo(14.6 * s, 15.5 * s)
      // <path d="M3.5 20c-.25-2.4.4-4.4 1.75-6.25C6.6 15.6 7.25 17.6 7 20" />
      ..moveTo(3.5 * s, 20.0 * s)
      ..cubicTo(
          3.25 * s, 17.6 * s, 3.9 * s, 15.6 * s, 5.25 * s, 13.75 * s)
      ..cubicTo(
          6.6 * s, 15.6 * s, 7.25 * s, 17.6 * s, 7.0 * s, 20.0 * s)
      // <path d="M17 20c-.25-2.4.4-4.4 1.75-6.25 1.35 1.85 2 3.85 1.75 6.25" />
      ..moveTo(17.0 * s, 20.0 * s)
      ..cubicTo(
          16.75 * s, 17.6 * s, 17.4 * s, 15.6 * s, 18.75 * s, 13.75 * s)
      ..cubicTo(
          20.1 * s, 15.6 * s, 20.75 * s, 17.6 * s, 20.5 * s, 20.0 * s)
      // <path d="M2 21h20" />
      ..moveTo(2.0 * s, 21.0 * s)
      ..lineTo(22.0 * s, 21.0 * s);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _KbiAiIconPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Official logo lockup: logo tile + "KBI" wordmark + tagline.
class AngkorLogo extends StatelessWidget {
  const AngkorLogo({
    super.key,
    this.size = 64,
    this.showName = false,
    this.showTagline = false,
  });

  final double size;
  final bool showName;
  final bool showTagline;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: S.appName,
      container: true,
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: AngkorTheme.white,
                borderRadius: BorderRadius.circular(size * 0.22),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                'assets/images/app_logo.png',
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  width: size,
                  height: size,
                  color: AngkorTheme.white,
                  alignment: Alignment.center,
                  child: Text(
                    'KBI',
                    style: TextStyle(
                      color: AngkorTheme.dark,
                      fontSize: size * 0.3,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            if (showName) ...[
              const SizedBox(height: 12),
              const Text(
                S.brand,
                style: TextStyle(
                  fontFamily: AngkorTheme.fontEnglish,
                  fontFamilyFallback: AngkorTheme.fontFallbackEn,
                  color: AngkorTheme.dark,
                  fontWeight: FontWeight.w700,
                  fontSize: 22,
                  letterSpacing: 2.2,
                  leadingDistribution: TextLeadingDistribution.even,
                ),
              ),
            ],
            if (showTagline) ...[
              const SizedBox(height: 4),
              const Text(
                S.tagline,
                style: TextStyle(
                  fontFamily: AngkorTheme.fontEnglish,
                  fontFamilyFallback: AngkorTheme.fontFallbackEn,
                  color: AngkorTheme.textSecondary,
                  fontSize: 10,
                  letterSpacing: 2.6,
                  fontWeight: FontWeight.w600,
                  leadingDistribution: TextLeadingDistribution.even,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Circular portrait avatar for Angkor Intelligence with optional live status dot.
class AngkorAiAvatar extends StatelessWidget {
  const AngkorAiAvatar({
    super.key,
    this.size = 40,
    this.showStatusDot = false,
    this.isOnline = true,
  });

  final double size;
  final bool showStatusDot;
  final bool isOnline;

  @override
  Widget build(BuildContext context) {
    final dotSize = (size * 0.26).clamp(8.0, 12.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AngkorTheme.lightGray,
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset(
              'assets/images/angkor_ai_avatar.png',
              width: size,
              height: size,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.22),
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => Container(
                color: AngkorTheme.lightGray,
                alignment: Alignment.center,
                child: KbiAiIcon(
                  size: size * 0.5,
                  color: AngkorTheme.dark,
                ),
              ),
            ),
          ),
          if (showStatusDot)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: dotSize,
                height: dotSize,
                padding: const EdgeInsets.all(1.5),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AngkorTheme.white,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isOnline ? AngkorTheme.success : AngkorTheme.gray,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Soft quiet-luxury white surface with an ultra-thin 0.75px mist hairline.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = AngkorTheme.white,
    this.onTap,
    this.borderColor = AngkorTheme.boxBorder,
    this.borderWidth = AngkorTheme.cardBorderWidth,
    this.borderRadius,
    this.elevated = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;
  final double borderWidth;
  final double? borderRadius;
  final VoidCallback? onTap;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius ?? AngkorTheme.radiusMedium);
    final side = borderWidth > 0 && borderColor != Colors.transparent
        ? BorderSide(color: borderColor, width: borderWidth)
        : BorderSide.none;
    return Material(
      color: color,
      shape: RoundedRectangleBorder(borderRadius: radius, side: side),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: onTap,
              child: Padding(padding: padding, child: child),
            ),
    );
  }
}

/// iOS "inset grouped" section: optional small header, white card, rows
/// separated by hairlines, optional footer note.
class GroupSection extends StatelessWidget {
  const GroupSection({
    super.key,
    required this.children,
    this.header,
    this.footer,
    this.dividerIndent = 16,
  });

  final List<Widget> children;
  final String? header;
  final String? footer;
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Semantics(
              header: true,
              child: Text(header!, style: tt.bodySmall),
            ),
          ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) Divider(indent: dividerIndent),
                children[i],
              ],
            ],
          ),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Text(footer!, style: tt.bodySmall),
          ),
      ],
    );
  }
}

/// Calm section title with generous top whitespace and an optional text action
/// (no icons in section headers).
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 10, left: 4),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: tt.headlineSmall),
            ),
          ),
          if (action != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: AngkorTheme.textSecondary,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(action!),
            ),
        ],
      ),
    );
  }
}

/// Small label + value. Place several in a [StatsCard].
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.valueColor = AngkorTheme.dark,
    this.icon,
  });

  final String label;
  final String value;
  final Color valueColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Semantics(
      label: '$label $value',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: tt.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: tt.titleLarge?.copyWith(
                color: valueColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One white card holding 2–3 [StatTile]s separated by hairlines.
class StatsCard extends StatelessWidget {
  const StatsCard({
    super.key,
    required this.stats,
    this.color = AngkorTheme.white,
  });
  final List<StatTile> stats;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: color,
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (var i = 0; i < stats.length; i++) ...[
              if (i > 0)
                const VerticalDivider(
                  width: 1,
                  thickness: 0.6,
                  color: AngkorTheme.border,
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: stats[i],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 24, color: AngkorTheme.gray),
          const SizedBox(height: 16),
          Text(title, style: tt.headlineSmall, textAlign: TextAlign.center),
          if (body.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(body, style: tt.bodyMedium, textAlign: TextAlign.center),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 20),
            ElevatedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

/// One sale or expense row (use inside a [GroupSection] or [AppCard]).
/// Clean, minimal layout: no coloured icon bubble, at most one icon per row.
class TxnTile extends StatelessWidget {
  const TxnTile({
    super.key,
    required this.txn,
    this.onTap,
    this.showDate = false,
  });
  final Txn txn;
  final VoidCallback? onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final title = txn.note.isEmpty ? s.typeLabel(txn.type) : txn.note;
    final when = showDate
        ? '${s.shortDate(txn.date)}, ${s.time(txn.date)}'
        : s.time(txn.date);
    final sub = [
      s.typeLabel(txn.type),
      when,
      if (txn.currency == Currency.khr) Money.khr(txn.originalMinor),
    ].join(' · ');
    final isSale = txn.isSale;

    return Semantics(
      button: onTap != null,
      label: '${s.typeLabel(txn.type)}, $title, ${signedAmount(txn)}, $when',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(
                  isSale ? LucideIcons.arrowDownLeft : LucideIcons.arrowUpRight,
                  size: 20,
                  color: AngkorTheme.textSecondary,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: tt.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sub,
                        style: tt.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  signedAmount(txn),
                  style: tt.titleMedium?.copyWith(
                    color: moneyColor(txn.type),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A clean list row with neutral 20px icon (no coloured icon bubble) and
/// at most one icon per row.
class RowTile extends StatelessWidget {
  const RowTile({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    this.iconColor,
    this.iconBackground,
    this.value,
    this.onTap,
    this.destructive = false,
    this.trailing,
    this.showChevron = true,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? leading;
  final Color? iconColor;
  final Color? iconBackground;
  final String? value;
  final VoidCallback? onTap;
  final bool destructive;
  final Widget? trailing;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final color = destructive ? AngkorTheme.error : AngkorTheme.dark;
    final hasLead = leading != null || icon != null;
    // At most one icon per row: show chevron only when there is no leading icon.
    final chevron = !hasLead && onTap != null && showChevron && !destructive;

    return Semantics(
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                if (leading != null) ...[
                  leading!,
                  const SizedBox(width: 14),
                ] else if (icon != null) ...[
                  Icon(
                    icon!,
                    size: 20,
                    color: destructive ? AngkorTheme.error : AngkorTheme.dark,
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: tt.bodyLarge?.copyWith(
                          color: color,
                          fontSize: 16,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      if (subtitle != null)
                        Text(subtitle!, style: tt.bodySmall),
                    ],
                  ),
                ),
                if (value != null) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 2,
                    child: Text(
                      value!,
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodyMedium?.copyWith(
                        color: AngkorTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
                if (trailing != null)
                  trailing!
                else if (chevron) ...[
                  const SizedBox(width: 6),
                  const Icon(
                    LucideIcons.chevronRight,
                    color: AngkorTheme.gray,
                    size: 20,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// iOS segmented control (sliding white thumb on a grey track).
class AppSegmented<T extends Object> extends StatelessWidget {
  const AppSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  final Map<T, String> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return SizedBox(
      width: double.infinity,
      child: CupertinoSlidingSegmentedControl<T>(
        groupValue: selected,
        backgroundColor: AngkorTheme.border,
        thumbColor: AngkorTheme.white,
        padding: const EdgeInsets.all(3),
        onValueChanged: (v) {
          if (v != null) onChanged(v);
        },
        children: {
          for (final e in segments.entries)
            e.key: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
              child: Text(
                e.value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.titleSmall?.copyWith(
                  fontWeight:
                      e.key == selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
        },
      ),
    );
  }
}

/// Screen with an Apple "large title" that scrolls away; the small title
/// fades into the top bar once the large one is gone.
class LargeTitleScaffold extends StatefulWidget {
  const LargeTitleScaffold({
    super.key,
    required this.title,
    required this.children,
    this.actions = const [],
    this.floatingActionButton,
    this.bottomPadding = 32,
    this.subtitle,
    this.brandHeader,
    this.hideLargeTitle = false,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final List<Widget> actions;
  final Widget? floatingActionButton;
  final double bottomPadding;
  final Widget? brandHeader;
  final bool hideLargeTitle;

  @override
  State<LargeTitleScaffold> createState() => _LargeTitleScaffoldState();
}

class _LargeTitleScaffoldState extends State<LargeTitleScaffold> {
  final _scroll = ScrollController();
  bool _compact = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final c = _scroll.hasClients && _scroll.offset > 44;
      if (c != _compact) setState(() => _compact = c);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final showBrand = widget.brandHeader != null && !_compact;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: widget.brandHeader != null ? 54 : 48,
        centerTitle: !showBrand,
        titleSpacing: showBrand ? 16 : null,
        title: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: _compact
              ? Text(widget.title, key: const ValueKey('t'))
              : widget.brandHeader != null
                  ? KeyedSubtree(
                      key: const ValueKey('brand'),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: widget.brandHeader!,
                      ),
                    )
                  : const SizedBox.shrink(),
        ),
        actions: [...widget.actions, const SizedBox(width: 4)],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(0.6),
          child: AnimatedOpacity(
            opacity: _compact ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: const Divider(),
          ),
        ),
      ),
      floatingActionButton: widget.floatingActionButton,
      body: ScreenBody(
        child: ListView(
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(16, 4, 16, widget.bottomPadding),
          children: [
            if (!widget.hideLargeTitle)
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(widget.title, style: tt.headlineLarge),
                    ),
                    if (widget.subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(widget.subtitle!, style: tt.bodyMedium),
                    ],
                  ],
                ),
              ),
            ...widget.children,
          ],
        ),
      ),
    );
  }
}

/// Asks before doing something that cannot be undone.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  bool destructive = true,
}) async {
  final s = context.sRead;
  final ok = await showAdaptiveDialog<bool>(
    context: context,
    builder: (ctx) {
      Widget action(
        String label,
        bool value, {
        bool isDestructive = false,
        bool isDefault = false,
      }) {
        if (_isApple) {
          return CupertinoDialogAction(
            isDestructiveAction: isDestructive,
            isDefaultAction: isDefault,
            onPressed: () => Navigator.pop(ctx, value),
            child: Text(label),
          );
        }
        return TextButton(
          onPressed: () => Navigator.pop(ctx, value),
          style: TextButton.styleFrom(
            foregroundColor:
                isDestructive ? AngkorTheme.error : AngkorTheme.dark,
          ),
          child: Text(label),
        );
      }

      return AlertDialog.adaptive(
        title: Text(title),
        content: Text(body),
        actions: [
          action(s.cancel, false, isDefault: !destructive),
          action(confirmLabel, true, isDestructive: destructive),
        ],
      );
    },
  );
  return ok ?? false;
}

/// Two-line notification content: bold "Kampuchea Business Intelligence" header
/// with the notification message rendered in normal weight underneath.
class KbiSnackContent extends StatelessWidget {
  const KbiSnackContent(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          S.fullAppName,
          style: TextStyle(
            fontFamily: AngkorTheme.fontEnglish,
            fontFamilyFallback: AngkorTheme.fontFallbackEn,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
            height: 1.15,
            color: AngkorTheme.white,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          text,
          style: const TextStyle(
            fontWeight: FontWeight.w400,
            fontSize: 13,
            height: 1.2,
            color: AngkorTheme.white,
          ),
        ),
      ],
    );
  }
}

void showSnack(
  BuildContext context,
  String text, {
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: KbiSnackContent(text),
      duration: const Duration(milliseconds: 2500),
      persist: false,
      action: actionLabel != null && onAction != null
          ? SnackBarAction(
              label: actionLabel,
              textColor: AngkorTheme.white,
              onPressed: onAction,
            )
          : null,
    ),
  );
}

/// Decimal amount input. Validates with [Money.parseMinor].
class AmountField extends StatelessWidget {
  const AmountField({
    super.key,
    required this.controller,
    required this.label,
    this.currency = Currency.usd,
    this.allowEmpty = false,
    this.helper,
    this.autofocus = false,
    this.extraValidator,
  });

  final TextEditingController controller;
  final String label;
  final Currency currency;
  final bool allowEmpty;
  final String? helper;
  final bool autofocus;
  final String? Function(int minor)? extraValidator;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return TextFormField(
      controller: controller,
      autofocus: autofocus,
      keyboardType:
          TextInputType.numberWithOptions(decimal: currency == Currency.usd),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9០-៩.,]')),
      ],
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 2,
        prefixText: currency == Currency.usd ? '\$ ' : null,
        suffixText: currency == Currency.khr ? '៛' : null,
      ),
      validator: (v) {
        if ((v ?? '').trim().isEmpty) return allowEmpty ? null : s.required;
        final minor = Money.parseMinor(v!, currency);
        if (minor == null) return s.invalidAmount;
        return extraValidator?.call(minor);
      },
    );
  }
}

/// Whole-number input (quantities, stock).
class CountField extends StatelessWidget {
  const CountField({
    super.key,
    required this.controller,
    required this.label,
    this.min = 0,
    this.helper,
    this.autofocus = false,
    this.extraValidator,
  });

  final TextEditingController controller;
  final String label;
  final int min;
  final String? helper;
  final bool autofocus;
  final String? Function(int value)? extraValidator;

  static int? parse(String v) {
    final t = Money.toLatinDigits(v).replaceAll(',', '').trim();
    if (!RegExp(r'^\d{1,9}$').hasMatch(t)) return null;
    return int.parse(t);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return TextFormField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9០-៩]')),
      ],
      decoration: InputDecoration(labelText: label, helperText: helper),
      validator: (v) {
        if ((v ?? '').trim().isEmpty) return s.required;
        final n = parse(v!);
        if (n == null || n < min) return s.invalidNumber;
        return extraValidator?.call(n);
      },
    );
  }
}

/// Max content width so tablets stay readable.
class ScreenBody extends StatelessWidget {
  const ScreenBody({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: child,
      ),
    );
  }
}

/// Square product thumbnail with borderless soft framing or a quiet placeholder.
class ProductPhoto extends StatelessWidget {
  const ProductPhoto({
    super.key,
    required this.file,
    this.size = 48,
    this.radius = AngkorTheme.radiusSmall,
  });

  final String? file;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    Widget placeholder() => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AngkorTheme.lightGray,
            borderRadius: BorderRadius.circular(radius),
          ),
          alignment: Alignment.center,
          child: const Icon(
            LucideIcons.package,
            size: 20,
            color: AngkorTheme.gray,
          ),
        );

    if (file == null) return placeholder();

    return FutureBuilder(
      future: ProductPhotos.ensureReady(),
      builder: (context, _) {
        final f = ProductPhotos.file(file);
        if (f == null) return placeholder();
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AngkorTheme.white,
            borderRadius: BorderRadius.circular(radius),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.file(
            f,
            width: size,
            height: size,
            fit: BoxFit.cover,
            cacheWidth: (size * 3).round(),
            errorBuilder: (_, _, _) => placeholder(),
          ),
        );
      },
    );
  }
}

/// Rounded shop brand logo avatar, falling back to a clean initial tile.
class ShopLogoAvatar extends StatelessWidget {
  const ShopLogoAvatar({
    super.key,
    required this.file,
    required this.shopName,
    this.size = 52,
    this.radius = AngkorTheme.radiusSmall,
  });

  final String? file;
  final String shopName;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final trimmed = shopName.trim();
    final initial =
        trimmed.isEmpty ? 'S' : trimmed.characters.first.toUpperCase();

    Widget fallback() => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AngkorTheme.dark,
            borderRadius: BorderRadius.circular(radius),
          ),
          alignment: Alignment.center,
          child: Text(
            initial,
            style: TextStyle(
              color: AngkorTheme.white,
              fontSize: size * 0.42,
              fontWeight: FontWeight.w700,
              fontFamily: AngkorTheme.fontEnglish,
              fontFamilyFallback: AngkorTheme.fontFallbackEn,
            ),
          ),
        );

    if (file == null) return fallback();

    return FutureBuilder(
      future: ShopPhotos.ensureReady(),
      builder: (context, _) {
        final f = ShopPhotos.file(file);
        if (f == null) return fallback();
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AngkorTheme.white,
            borderRadius: BorderRadius.circular(radius),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.file(
            f,
            width: size,
            height: size,
            fit: BoxFit.cover,
            cacheWidth: (size * 3).round(),
            errorBuilder: (_, _, _) => fallback(),
          ),
        );
      },
    );
  }
}

/// Full-width shop cover banner image (returns empty when no file is set).
class ShopBannerImage extends StatelessWidget {
  const ShopBannerImage({
    super.key,
    required this.file,
    this.height = 112,
  });

  final String? file;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (file == null) return const SizedBox.shrink();
    return FutureBuilder(
      future: ShopPhotos.ensureReady(),
      builder: (context, _) {
        final f = ShopPhotos.file(file);
        if (f == null) return const SizedBox.shrink();
        return SizedBox(
          height: height,
          width: double.infinity,
          child: Image.file(
            f,
            width: double.infinity,
            height: height,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}

/// Asks for camera, gallery or remove, then reports the new shop photo.
/// Shared by sign-up (logo) and Shop info (logo and banner).
Future<void> pickShopPhoto(
  BuildContext context, {
  required bool isLogo,
  required String? current,
  required ValueChanged<String?> onChanged,
  ValueChanged<String>? onTempFileCreated,
}) async {
  final s = context.sRead;
  final choice = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(LucideIcons.camera, size: 20),
            title: Text(s.takeProductPhoto),
            onTap: () => Navigator.pop(ctx, 'camera'),
          ),
          ListTile(
            leading: const Icon(LucideIcons.image, size: 20),
            title: Text(s.chooseFromGallery),
            onTap: () => Navigator.pop(ctx, 'gallery'),
          ),
          if (current != null)
            ListTile(
              leading: const Icon(LucideIcons.trash2, size: 20),
              title: Text(
                s.removePhoto,
                style: const TextStyle(color: AngkorTheme.error),
              ),
              onTap: () => Navigator.pop(ctx, 'remove'),
            ),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  if (choice == 'remove') {
    onChanged(null);
    return;
  }
  try {
    final name = await ShopPhotos.pick(
      camera: choice == 'camera',
      prefix: isLogo ? 'shop_logo' : 'shop_banner',
      maxWidth: isLogo ? 800 : 1600,
    );
    if (name == null) return;
    if (!context.mounted) {
      await ShopPhotos.delete(name);
      return;
    }
    onTempFileCreated?.call(name);
    onChanged(name);
  } catch (_) {
    if (context.mounted) showSnack(context, s.photoFailed);
  }
}

/// Picker for the shop logo and banner in Shop info.
class ShopBrandMediaPicker extends StatefulWidget {
  const ShopBrandMediaPicker({
    super.key,
    required this.logoFile,
    required this.bannerFile,
    required this.shopName,
    required this.onLogoChanged,
    required this.onBannerChanged,
    this.onTempFileCreated,
  });

  final String? logoFile;
  final String? bannerFile;
  final String shopName;
  final ValueChanged<String?> onLogoChanged;
  final ValueChanged<String?> onBannerChanged;
  final ValueChanged<String>? onTempFileCreated;

  @override
  State<ShopBrandMediaPicker> createState() => _ShopBrandMediaPickerState();
}

class _ShopBrandMediaPickerState extends State<ShopBrandMediaPicker> {
  bool _picking = false;

  Future<void> _pickMedia({
    required bool isLogo,
    required String? current,
    required ValueChanged<String?> onChanged,
  }) async {
    if (_picking) return;
    setState(() => _picking = true);
    await pickShopPhoto(
      context,
      isLogo: isLogo,
      current: current,
      onChanged: onChanged,
      onTempFileCreated: widget.onTempFileCreated,
    );
    if (mounted) setState(() => _picking = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final hasBanner = widget.bannerFile != null;
    final hasLogo = widget.logoFile != null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AngkorTheme.lightGray,
        borderRadius: BorderRadius.circular(AngkorTheme.radiusMedium),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.shopBrandOptional, style: tt.titleSmall),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  key: const ValueKey('shop_logo_picker'),
                  borderRadius:
                      BorderRadius.circular(AngkorTheme.radiusSmall),
                  onTap: _picking
                      ? null
                      : () => _pickMedia(
                            isLogo: true,
                            current: widget.logoFile,
                            onChanged: widget.onLogoChanged,
                          ),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AngkorTheme.white,
                      borderRadius:
                          BorderRadius.circular(AngkorTheme.radiusSmall),
                    ),
                    child: Row(
                      children: [
                        hasLogo
                            ? ShopLogoAvatar(
                                file: widget.logoFile,
                                shopName: widget.shopName,
                                size: 42,
                                radius: AngkorTheme.radiusSmall,
                              )
                            : Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: AngkorTheme.lightGray,
                                  borderRadius: BorderRadius.circular(
                                      AngkorTheme.radiusSmall),
                                ),
                                child: const Icon(
                                  LucideIcons.store,
                                  size: 20,
                                  color: AngkorTheme.dark,
                                ),
                              ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                hasLogo ? s.changeLogo : s.addLogo,
                                style: tt.titleSmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                s.shopBrandLogo,
                                style: tt.bodySmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  key: const ValueKey('shop_banner_picker'),
                  borderRadius:
                      BorderRadius.circular(AngkorTheme.radiusSmall),
                  onTap: _picking
                      ? null
                      : () => _pickMedia(
                            isLogo: false,
                            current: widget.bannerFile,
                            onChanged: widget.onBannerChanged,
                          ),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AngkorTheme.white,
                      borderRadius:
                          BorderRadius.circular(AngkorTheme.radiusSmall),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AngkorTheme.lightGray,
                            borderRadius: BorderRadius.circular(
                                AngkorTheme.radiusSmall),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: hasBanner
                              ? ShopBannerImage(
                                  file: widget.bannerFile,
                                  height: 42,
                                )
                              : const Icon(
                                  LucideIcons.image,
                                  size: 20,
                                  color: AngkorTheme.dark,
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                hasBanner ? s.changeBanner : s.addBanner,
                                style: tt.titleSmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                s.shopBanner,
                                style: tt.bodySmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
