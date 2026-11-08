import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_locale.dart';
import '../../../core/theme/angkor_theme.dart';
import '../../orders/presentation/order_history_screen.dart';

class CustomerProfileScreen extends ConsumerWidget {
  const CustomerProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(localeProvider);
    final isKm = language == AppLanguage.km;

    return Scaffold(
      backgroundColor: AngkorTheme.white,
      body: Stack(
        children: [
          // 1. Subtle Diagonal Pale Green Accent Wave in top right corner (Screen 04)
          Positioned(
            top: 0,
            right: 0,
            child: IgnorePointer(
              child: CustomPaint(
                size: const Size(220, 180),
                painter: _TopWaveAccentPainter(),
              ),
            ),
          ),

          // 2. Main Content
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              children: [
                // Top Action Bar with Settings Gear on right
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SizedBox(width: 40), // spacer for balance
                    IconButton(
                      icon: const Icon(
                        Icons.settings_outlined,
                        size: 22,
                        color: AngkorTheme.dark,
                      ),
                      onPressed: () => _showSettingsSheet(context, ref, isKm),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Customer Profile Header (Avatar + Name + Phone)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Circular Avatar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(32),
                      child: Image.asset(
                        'assets/images/avatar_sophy.png',
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          width: 64,
                          height: 64,
                          decoration: const BoxDecoration(
                            color: AngkorTheme.lightGray,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const Icon(Icons.person, size: 32, color: AngkorTheme.gray),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Name
                    Text(
                      'Sophy Chan',
                      style: AngkorTheme.khmerTextTheme().titleMedium?.copyWith(
                            color: AngkorTheme.dark,
                            fontWeight: FontWeight.w700,
                            fontSize: 20,
                          ),
                    ),
                    const SizedBox(height: 4),
                    // Phone
                    Text(
                      '+855 12 345 678',
                      style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                            color: AngkorTheme.gray,
                            fontSize: 13,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),

                // Menu Items List (Matching Screen 04 rows)
                _buildMenuItem(
                  icon: Icons.calendar_today_outlined,
                  title: isKm ? 'ការកក់ & ប្រវត្តិការកុម្ម៉ង់' : 'My Bookings',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const OrderHistoryScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 1, color: AngkorTheme.border),

                _buildMenuItem(
                  icon: Icons.account_balance_wallet_outlined,
                  title: isKm ? 'កាបូប & ការទូទាត់' : 'My Wallet',
                  onTap: () => _showWalletNotice(context, isKm),
                ),
                const Divider(height: 1, color: AngkorTheme.border),

                _buildMenuItem(
                  icon: Icons.favorite_border,
                  title: isKm ? 'កន្លែង & ហាងពេញចិត្ត' : 'Favorites',
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(isKm ? 'ហាងពេញចិត្ត៖ គុយទាវភ្នំពេញ (BKK1)' : 'Saved 1 favorite: Phnom Penh Noodles (BKK1)'),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                ),
                const Divider(height: 1, color: AngkorTheme.border),

                _buildMenuItem(
                  icon: Icons.help_outline,
                  title: isKm ? 'ជំនួយ & ការគាំទ្រ' : 'Help & Support',
                  onTap: () => _showSupportModal(context, isKm),
                ),
                const Divider(height: 1, color: AngkorTheme.border),

                _buildMenuItem(
                  icon: Icons.info_outline,
                  title: isKm ? 'អំពី អង្គរ (About ANGKOR)' : 'About ANGKOR',
                  onTap: () => _showAboutModal(context, isKm),
                ),
                const SizedBox(height: 40),

                // Log Out Button (Matching Screen 04 bottom action)
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(isKm ? 'បានចេញពីគណនីដោយជោគជ័យ' : 'Session signed out safely.'),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AngkorTheme.lightGray,
                      foregroundColor: AngkorTheme.dark,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      isKm ? 'ចាកចេញ' : 'Log Out',
                      style: AngkorTheme.khmerTextTheme().bodyMedium?.copyWith(
                            color: AngkorTheme.dark,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Row(
          children: [
            Icon(icon, size: 22, color: AngkorTheme.dark),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: AngkorTheme.khmerTextTheme().bodyMedium?.copyWith(
                      color: AngkorTheme.dark,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 20,
              color: AngkorTheme.gray,
            ),
          ],
        ),
      ),
    );
  }

  void _showSettingsSheet(BuildContext context, WidgetRef ref, bool isKm) {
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
              isKm ? 'ការកំណត់ភាសា (Language Settings)' : 'Language Settings',
              style: AngkorTheme.khmerTextTheme().titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('ភាសាខ្មែរ (Khmer)'),
              trailing: isKm ? const Icon(Icons.check, color: AngkorTheme.dark) : null,
              onTap: () {
                ref.read(localeProvider.notifier).setKhmer();
                Navigator.pop(ctx);
              },
            ),
            const Divider(color: AngkorTheme.border),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('English'),
              trailing: !isKm ? const Icon(Icons.check, color: AngkorTheme.dark) : null,
              onTap: () {
                ref.read(localeProvider.notifier).setEnglish();
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showWalletNotice(BuildContext context, bool isKm) {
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
              isKm ? 'ព័ត៌មានការទូទាត់ផ្ទាល់ (0% Fee)' : 'Direct Payment Model',
              style: AngkorTheme.khmerTextTheme().titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              isKm
                  ? 'អង្គរ មិនកាន់កាប់លុយរបស់លោកអ្នកឡើយ។ រាល់ការទូទាត់ត្រូវបានធ្វើឡើងដោយផ្ទាល់ (ជាសាច់ប្រាក់ ឬ Bakong KHQR) ទៅកាន់ហាង និងអ្នកដឹកជញ្ជូន។'
                  : 'ANGKOR does not hold client balances. All orders are settled directly with merchants and delivery drivers via Bakong KHQR or Cash on delivery.',
              style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                    color: AngkorTheme.gray,
                    height: 1.5,
                  ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AngkorTheme.dark,
                  foregroundColor: AngkorTheme.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(isKm ? 'យល់ព្រម' : 'Understood'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSupportModal(BuildContext context, bool isKm) {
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
              isKm ? 'ផ្នែកជំនួយអតិថិជន ANGKOR' : 'ANGKOR Customer Support',
              style: AngkorTheme.khmerTextTheme().titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 12),
            Text(
              '+855 23 999 888 • support@angkor.app\nTelegram: @AngkorSupport',
              style: AngkorTheme.khmerTextTheme().bodyMedium?.copyWith(
                    height: 1.6,
                  ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _showAboutModal(BuildContext context, bool isKm) {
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
              'ANGKOR • អង្គរ',
              style: AngkorTheme.khmerTextTheme().titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Cambodia, connected.',
              style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                    color: AngkorTheme.gray,
                  ),
            ),
            const SizedBox(height: 12),
            Text(
              'Version 1.0.0-mvp (Build 20261108)\nFounded in Phnom Penh, Cambodia.',
              style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                    color: AngkorTheme.gray,
                    height: 1.5,
                  ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

/// Custom painter for the delicate diagonal pale green accent wave on Screen 04
class _TopWaveAccentPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AngkorTheme.paleGreen.withValues(alpha: 0.55)
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(size.width * 0.25, 0)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height * 0.45,
        size.width,
        size.height * 0.85,
      )
      ..lineTo(size.width, 0)
      ..close();

    canvas.drawPath(path, paint);

    // Subtle second lighter layer
    final lightPaint = Paint()
      ..color = AngkorTheme.paleGreen.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;

    final lightPath = Path()
      ..moveTo(size.width * 0.05, 0)
      ..quadraticBezierTo(
        size.width * 0.35,
        size.height * 0.65,
        size.width,
        size.height,
      )
      ..lineTo(size.width, size.height * 0.85)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height * 0.45,
        size.width * 0.25,
        0,
      )
      ..close();

    canvas.drawPath(lightPath, lightPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
