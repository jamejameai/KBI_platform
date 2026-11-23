import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../money.dart';
import '../theme/angkor_theme.dart';

/// Smoothly animates a US-cent amount when periods or records change.
/// Renders immediately when Reduce Motion is enabled.
class AnimatedAmount extends StatelessWidget {
  const AnimatedAmount({
    super.key,
    required this.cents,
    required this.style,
    this.short = false,
    this.signed = false,
    this.prefix = '',
    this.duration = const Duration(milliseconds: 260),
  });

  final int cents;
  final TextStyle? style;
  final bool short;
  final bool signed;
  final String prefix;
  final Duration duration;

  String _format(int c) {
    final absVal = short ? Money.usdShort(c.abs()) : Money.usd(c.abs());
    if (c < 0) return '$prefix−$absVal';
    if (signed && c > 0) return '$prefix+$absVal';
    return '$prefix$absVal';
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    if (reduce) {
      return Text(_format(cents), style: style);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: cents.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, value, _) => Text(_format(value.round()), style: style),
    );
  }
}

/// Subtle staggered entrance motion (fade + gentle upward settle, ~240ms).
/// Respects accessibility Reduce Motion automatically.
class EntranceFadeSlide extends StatefulWidget {
  const EntranceFadeSlide({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offsetY = 10.0,
    this.duration = const Duration(milliseconds: 240),
  });

  final Widget child;
  final Duration delay;
  final double offsetY;
  final Duration duration;

  @override
  State<EntranceFadeSlide> createState() => _EntranceFadeSlideState();
}

class _EntranceFadeSlideState extends State<EntranceFadeSlide>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _ctrl,
    curve: Curves.easeOutCubic,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      _ctrl.value = 1.0;
    } else if (widget.delay == Duration.zero) {
      _ctrl.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      child: widget.child,
      builder: (_, child) {
        final v = _curve.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, widget.offsetY * (1 - v)),
            child: child,
          ),
        );
      },
    );
  }
}

/// Tactile pressable wrapper with subtle opacity feedback (no layout jitter).
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.haptic = true,
    this.pressedScale = 0.98,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool haptic;
  final double pressedScale;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: () {
        if (widget.haptic) HapticFeedback.selectionClick();
        widget.onTap?.call();
      },
      child: AnimatedOpacity(
        opacity: _down ? 0.72 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Compact percentage delta badge (+12.4% / -4.1%).
class TrendPill extends StatelessWidget {
  const TrendPill({
    super.key,
    required this.percent,
    this.onDark = false,
  });

  final double percent;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final positive = percent >= 0;
    final Color fg;
    final Color bg;
    if (onDark) {
      fg = AngkorTheme.white;
      bg = AngkorTheme.white.withValues(alpha: 0.14);
    } else {
      fg = positive ? AngkorTheme.success : AngkorTheme.error;
      bg = AngkorTheme.lightGray;
    }
    final formatted =
        '${positive ? '+' : ''}${percent.toStringAsFixed(percent.abs() >= 10 ? 0 : 1)}%';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            positive ? LucideIcons.trendingUp : LucideIcons.trendingDown,
            size: 14,
            color: fg,
          ),
          const SizedBox(width: 4),
          Text(
            formatted,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: fg,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Renders the KBI Angkor Wat temple asset as a clean silhouette on hero cards.
class AngkorTempleSilhouette extends StatelessWidget {
  const AngkorTempleSilhouette({
    super.key,
    this.width = 240,
    this.opacity = 0.24,
    this.tint = AngkorTheme.lightGreen,
  });

  final double width;
  final double opacity;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final r = (tint.r * 255.0).roundToDouble();
    final g = (tint.g * 255.0).roundToDouble();
    final b = (tint.b * 255.0).roundToDouble();
    final matrix = <double>[
      0, 0, 0, 0, r,
      0, 0, 0, 0, g,
      0, 0, 0, 0, b,
      -0.38, -0.38, -0.34, 0, 250,
    ];
    return IgnorePointer(
      child: Opacity(
        opacity: opacity,
        child: SizedBox(
          width: width,
          child: ShaderMask(
            shaderCallback: (rect) => const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Colors.transparent, Colors.white],
              stops: [0.0, 0.22],
            ).createShader(rect),
            blendMode: BlendMode.dstIn,
            child: ShaderMask(
              shaderCallback: (rect) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.white, Colors.transparent],
                stops: [0.0, 0.70, 1.0],
              ).createShader(rect),
              blendMode: BlendMode.dstIn,
              child: ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: 0.54,
                  child: ColorFiltered(
                    colorFilter: ColorFilter.matrix(matrix),
                    child: Image.asset(
                      'assets/images/angkor_watermark_temple.png',
                      width: width,
                      fit: BoxFit.fitWidth,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
