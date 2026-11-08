import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_locale.dart';
import '../../../core/theme/angkor_theme.dart';

class DeliveryTrackingScreen extends ConsumerWidget {
  final VoidCallback? onBack;

  const DeliveryTrackingScreen({
    super.key,
    this.onBack,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(localeProvider);
    final isKm = language == AppLanguage.km;

    return Scaffold(
      backgroundColor: AngkorTheme.white,
      body: Stack(
        children: [
          // 1. Full-Screen Map Layer (Subtle, Apple-inspired light map)
          Positioned.fill(
            child: CustomPaint(
              painter: _AppleMapPainter(),
              child: Container(),
            ),
          ),

          // 2. Transparent Header with Back and Support Actions
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Back button
                    InkWell(
                      onTap: () {
                        if (onBack != null) {
                          onBack!();
                        } else if (Navigator.canPop(context)) {
                          Navigator.pop(context);
                        }
                      },
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AngkorTheme.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.arrow_back,
                          size: 20,
                          color: AngkorTheme.dark,
                        ),
                      ),
                    ),
                    // Support button (headset)
                    InkWell(
                      onTap: () {
                        _showSupportSheet(context, isKm);
                      },
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AngkorTheme.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.headset_mic_outlined,
                          size: 20,
                          color: AngkorTheme.dark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 3. Floating Bottom Information Panel (Matching Reference Screen 03)
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: SafeArea(
              top: false,
              child: Container(
                decoration: BoxDecoration(
                  color: AngkorTheme.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title & Status
                    Text(
                      isKm ? 'ការកុម្ម៉ង់កំពុងធ្វើដំណើរ' : 'Your order is on the way',
                      style: AngkorTheme.khmerTextTheme().titleMedium?.copyWith(
                            color: AngkorTheme.dark,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isKm ? 'មកដល់ក្នុងរយៈពេល ១២ នាទី • ២.៥ គ.ម' : 'Arriving in 12 min • 2.5 km',
                      style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                            color: AngkorTheme.gray,
                            fontSize: 13,
                          ),
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1, color: AngkorTheme.border),
                    const SizedBox(height: 16),

                    // Driver Row
                    Row(
                      children: [
                        // Driver Avatar
                        ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Image.asset(
                            'assets/images/avatar_sokha.png',
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              width: 44,
                              height: 44,
                              color: AngkorTheme.lightGray,
                              alignment: Alignment.center,
                              child: const Icon(Icons.person, color: AngkorTheme.gray),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Driver Name & Rating
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isKm ? 'សុខា (Sokha)' : 'Sokha',
                                style: AngkorTheme.khmerTextTheme().bodyMedium?.copyWith(
                                      color: AngkorTheme.dark,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.star,
                                    size: 14,
                                    color: Colors.amber,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '4.9',
                                    style: AngkorTheme.khmerTextTheme().labelSmall?.copyWith(
                                          color: AngkorTheme.gray,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        // Call action button
                        _buildCircleActionButton(
                          icon: Icons.phone_outlined,
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(isKm ? 'កំពុងទូរស័ព្ទទៅកាន់អ្នកដឹកជញ្ជូន...' : 'Calling driver (+855 98 765 432)...'),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 10),
                        // Message action button
                        _buildCircleActionButton(
                          icon: Icons.chat_bubble_outline,
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(isKm ? 'សារផ្ទាល់ជាមួយអ្នកដឹកជញ្ជូន...' : 'Direct chat with Sokha...'),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Primary Button: "View Details" (Matching Screen 03)
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () {
                          _showOrderDetailsSheet(context, isKm);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AngkorTheme.dark,
                          foregroundColor: AngkorTheme.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          isKm ? 'មើលព័ត៌មានលម្អិត' : 'View Details',
                          style: AngkorTheme.khmerTextTheme().bodyMedium?.copyWith(
                                color: AngkorTheme.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircleActionButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AngkorTheme.lightGray,
          shape: BoxShape.circle,
          border: Border.all(color: AngkorTheme.border, width: 0.5),
        ),
        child: Icon(
          icon,
          size: 18,
          color: AngkorTheme.dark,
        ),
      ),
    );
  }

  void _showOrderDetailsSheet(BuildContext context, bool isKm) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: AngkorTheme.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AngkorTheme.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isKm ? 'ព័ត៌មានលម្អិតនៃការកុម្ម៉ង់ (#ORD-8821)' : 'Order Details (#ORD-8821)',
              style: AngkorTheme.khmerTextTheme().titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 12),
            Text(
              isKm ? 'ហាង: គុយទាវភ្នំពេញ សាខាបឹងកេងកង' : 'Merchant: Phnom Penh Noodles (BKK1)',
              style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                    color: AngkorTheme.gray,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              isKm ? 'មុខទំនិញ: 1x គុយទាវសាច់គោពិសេស, 1x កាហ្វេទឹកដោះគោ' : 'Items: 1x Special Beef Noodle, 1x Milk Coffee',
              style: AngkorTheme.khmerTextTheme().bodySmall,
            ),
            const SizedBox(height: 12),
            const Divider(color: AngkorTheme.border),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isKm ? 'សរុប (ទូទាត់ផ្ទាល់ពេលដឹកដល់)' : 'Total (Direct Cash/KHQR on delivery)',
                  style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                Text(
                  '23,000 ៛ (\$5.75)',
                  style: AngkorTheme.khmerTextTheme().bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  void _showSupportSheet(BuildContext context, bool isKm) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: AngkorTheme.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isKm ? 'ជំនួយការដឹកជញ្ជូន ANGKOR' : 'ANGKOR Delivery Support',
              style: AngkorTheme.khmerTextTheme().titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              isKm ? 'ក្រុមការងារស្ថាបនិក និងជំនួយការត្រៀមជួយលោកអ្នក ២៤/៧' : 'Our dispatch hotline is available 24/7 for order inquiries.',
              style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                    color: AngkorTheme.gray,
                  ),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.phone, color: AngkorTheme.dark),
              title: const Text('+855 23 999 888'),
              subtitle: Text(isKm ? 'ខ្សែទូរស័ព្ទទាន់ហេតុការណ៍' : 'Hotline Call'),
              onTap: () => Navigator.pop(ctx),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.send, color: AngkorTheme.dark),
              title: const Text('@AngkorSupport'),
              subtitle: Text(isKm ? 'ឆាតតាមតេឡេក្រាម' : 'Telegram Support Channel'),
              onTap: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom Painter reproducing the minimalist light Apple-inspired map from Screen 03
class _AppleMapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // 1. Background light map fill
    final bgPaint = Paint()..color = const Color(0xFFF7F8F7);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    // 2. Subtle park / water shapes (pale green/gray tints)
    final parkPaint = Paint()..color = const Color(0xFFEFF5F0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.55, size.height * 0.15, size.width * 0.4, size.height * 0.35),
        const Radius.circular(30),
      ),
      parkPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.05, size.height * 0.45, size.width * 0.35, size.height * 0.3),
        const Radius.circular(24),
      ),
      parkPaint,
    );

    // 3. Subtle road grid (thin light lines)
    final roadPaint = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..strokeWidth = 10
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final roadBorderPaint = Paint()
      ..color = const Color(0xFFE5E9E5)
      ..strokeWidth = 12
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Draw main avenue
    final path1 = Path()
      ..moveTo(0, size.height * 0.35)
      ..lineTo(size.width, size.height * 0.25);
    canvas.drawPath(path1, roadBorderPaint);
    canvas.drawPath(path1, roadPaint);

    final path2 = Path()
      ..moveTo(size.width * 0.2, 0)
      ..lineTo(size.width * 0.3, size.height);
    canvas.drawPath(path2, roadBorderPaint);
    canvas.drawPath(path2, roadPaint);

    final path3 = Path()
      ..moveTo(size.width * 0.7, 0)
      ..lineTo(size.width * 0.8, size.height);
    canvas.drawPath(path3, roadBorderPaint);
    canvas.drawPath(path3, roadPaint);

    // 4. Soft Sage Green Delivery Route Line (Matching Screen 03)
    final routePaint = Paint()
      ..color = AngkorTheme.green
      ..strokeWidth = 6.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final routePath = Path()
      ..moveTo(size.width * 0.28, size.height * 0.52)
      ..lineTo(size.width * 0.42, size.height * 0.38)
      ..lineTo(size.width * 0.65, size.height * 0.38)
      ..lineTo(size.width * 0.72, size.height * 0.23);

    // Subtle route shadow
    canvas.drawPath(
      routePath,
      Paint()
        ..color = AngkorTheme.paleGreen.withValues(alpha: 0.5)
        ..strokeWidth = 12
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(routePath, routePaint);

    // 5. Destination Pin (Dark teardrop marker)
    final destX = size.width * 0.72;
    final destY = size.height * 0.23;
    final pinPaint = Paint()..color = AngkorTheme.dark;
    canvas.drawCircle(Offset(destX, destY), 8, pinPaint);
    canvas.drawCircle(Offset(destX, destY), 4, Paint()..color = AngkorTheme.white);

    // 6. Delivery Vehicle Marker (Car/Bike Icon on Route)
    final vehicleX = size.width * 0.28;
    final vehicleY = size.height * 0.52;
    // Circular halo
    canvas.drawCircle(
      Offset(vehicleX, vehicleY),
      16,
      Paint()..color = AngkorTheme.white,
    );
    canvas.drawCircle(
      Offset(vehicleX, vehicleY),
      16,
      Paint()
        ..color = AngkorTheme.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    // Green vehicle pill
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(vehicleX, vehicleY), width: 14, height: 22),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xFF386641),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
