import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_locale.dart';
import '../../../core/theme/angkor_theme.dart';
import '../../orders/presentation/order_history_screen.dart';
import '../../profile/presentation/customer_profile_screen.dart';
import 'explore_home_screen.dart';

class MainShellScreen extends ConsumerStatefulWidget {
  const MainShellScreen({super.key});

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen> {
  int _currentTabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(localeProvider);
    final isKm = language == AppLanguage.km;

    return Scaffold(
      backgroundColor: AngkorTheme.white,
      body: IndexedStack(
        index: _currentTabIndex,
        children: [
          // Tab 0: Customer Home (Screen 02)
          ExploreHomeScreen(
            onOpenProfile: () => setState(() => _currentTabIndex = 3),
            onOpenOrders: () => setState(() => _currentTabIndex = 2),
          ),

          // Tab 1: Explore Destinations & Cultural Experiences
          _buildExplorePlaceholder(isKm),

          // Tab 2: Orders / Bookings
          const OrderHistoryScreen(),

          // Tab 3: Customer Profile (Screen 04)
          const CustomerProfileScreen(),
        ],
      ),
      // Understated 4-Item Bottom Navigation (Matching Reference Moodboard)
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AngkorTheme.white,
          border: Border(
            top: BorderSide(
              color: AngkorTheme.border,
              width: 1,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 56,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(
                  index: 0,
                  icon: Icons.home_rounded,
                  unselectedIcon: Icons.home_outlined,
                  label: isKm ? 'ទំព័រដើម' : 'Home',
                ),
                _buildNavItem(
                  index: 1,
                  icon: Icons.explore_rounded,
                  unselectedIcon: Icons.explore_outlined,
                  label: isKm ? 'រុករក' : 'Explore',
                ),
                _buildNavItem(
                  index: 2,
                  icon: Icons.calendar_today_rounded,
                  unselectedIcon: Icons.calendar_today_outlined,
                  label: isKm ? 'ការកក់' : 'Bookings',
                ),
                _buildNavItem(
                  index: 3,
                  icon: Icons.grid_view_rounded,
                  unselectedIcon: Icons.grid_view_outlined,
                  label: isKm ? 'បន្ថែម' : 'More',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData unselectedIcon,
    required String label,
  }) {
    final isSelected = _currentTabIndex == index;

    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _currentTabIndex = index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isSelected ? icon : unselectedIcon,
              size: 22,
              color: isSelected ? AngkorTheme.green : AngkorTheme.gray,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: AngkorTheme.khmerTextTheme().labelSmall?.copyWith(
                    color: isSelected ? AngkorTheme.dark : AngkorTheme.gray,
                    fontSize: 10,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExplorePlaceholder(bool isKm) {
    return Scaffold(
      backgroundColor: AngkorTheme.white,
      appBar: AppBar(
        title: Text(isKm ? 'រុករកកម្ពុជា' : 'Explore Cambodia'),
        backgroundColor: AngkorTheme.white,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            isKm ? 'គោលដៅទេសចរណ៍ & វប្បធម៌' : 'Destinations & Heritage',
            style: AngkorTheme.khmerTextTheme().titleSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(
              'assets/images/featured_angkor_wat.png',
              height: 200,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isKm
                ? 'ស្វែងយល់ពីប្រាង្គប្រាសាទបុរាណ ទេសភាពធម្មជាតិ និងបទពិសោធន៍ម្ហូបអាហារខ្មែរពិតៗ។'
                : 'Discover ancient temples, breathtaking nature, and authentic culinary heritage.',
            style: AngkorTheme.khmerTextTheme().bodyMedium?.copyWith(
                  color: AngkorTheme.gray,
                  height: 1.5,
                ),
          ),
        ],
      ),
    );
  }
}
