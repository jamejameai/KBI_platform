import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_locale.dart';
import '../../../core/theme/angkor_theme.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(localeProvider);
    final strings = AppStrings(language);
    final isKm = strings.isKm;

    return Scaffold(
      backgroundColor: AngkorTheme.white,
      appBar: AppBar(
        title: Text(strings.accountNav),
        backgroundColor: AngkorTheme.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: AngkorTheme.khmerTextTheme().titleMedium?.copyWith(
              color: AngkorTheme.dark,
              fontWeight: FontWeight.w600,
            ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        children: [
          // User Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AngkorTheme.lightGray,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AngkorTheme.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AngkorTheme.dark,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Center(
                    child: Text(
                      'A',
                      style: AngkorTheme.khmerTextTheme().titleMedium?.copyWith(
                            color: AngkorTheme.white,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isKm ? 'អតិថិជន អង្គរ' : 'Angkor Customer',
                        style: AngkorTheme.khmerTextTheme().titleSmall?.copyWith(
                              color: AngkorTheme.dark,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '+855 12 345 678',
                        style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                              color: AngkorTheme.gray,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isKm ? 'សមាជិកតាំងពី ខែវិច្ឆិកា ២០២៦' : 'Member since Nov 2026',
                        style: AngkorTheme.khmerTextTheme().labelSmall?.copyWith(
                              color: AngkorTheme.gray,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Section 1: Preferences & Language
          _buildSectionHeader(isKm ? 'ការកំណត់ភាសា' : 'Language Preferences'),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: AngkorTheme.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AngkorTheme.border),
            ),
            child: Column(
              children: [
                _buildLanguageTile(
                  title: 'ភាសាខ្មែរ (Khmer)',
                  isSelected: language == AppLanguage.km,
                  onTap: () => ref.read(localeProvider.notifier).setKhmer(),
                ),
                const Divider(height: 1, color: AngkorTheme.border),
                _buildLanguageTile(
                  title: 'English',
                  isSelected: language == AppLanguage.en,
                  onTap: () => ref.read(localeProvider.notifier).setEnglish(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Section 2: Saved Delivery Locations
          _buildSectionHeader(isKm ? 'អាសយដ្ឋានបានរក្សាទុក' : 'Saved Addresses'),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: AngkorTheme.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AngkorTheme.border),
            ),
            child: Column(
              children: [
                _buildAddressTile(
                  label: isKm ? 'ផ្ទះ (Home)' : 'Home',
                  address: 'Street 310, Boeung Keng Kang 1, Phnom Penh',
                  isDefault: true,
                ),
                const Divider(height: 1, color: AngkorTheme.border),
                _buildAddressTile(
                  label: isKm ? 'កន្លែងធ្វើការ (Work)' : 'Work',
                  address: 'Exchange Square, Wat Phnom, Phnom Penh',
                  isDefault: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Section 3: Transparent Policy Notice
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AngkorTheme.paleGreen.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AngkorTheme.green.withValues(alpha: 0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isKm ? 'គោលការណ៍ថ្លៃសេវា ០%' : '0% Commission Policy',
                  style: AngkorTheme.khmerTextTheme().labelMedium?.copyWith(
                        color: AngkorTheme.dark,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  isKm
                      ? 'អង្គរ មិនកាត់កម្រៃជើងសារពីហាង ឬអ្នកដឹកជញ្ជូនឡើយ។ រាល់ការទូទាត់ត្រូវបានធ្វើឡើងដោយផ្ទាល់រវាងអតិថិជន ហាង និងអ្នកដឹកជញ្ជូន។'
                      : 'ANGKOR takes 0% commission from merchants and drivers. All product and delivery payments are settled directly without intermediary fund holding.',
                  style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                        color: AngkorTheme.dark,
                        fontSize: 12,
                        height: 1.5,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Section 4: Support & Legal
          _buildSectionHeader(isKm ? 'ជំនួយ & ព័ត៌មាន' : 'Support & Legal'),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: AngkorTheme.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AngkorTheme.border),
            ),
            child: Column(
              children: [
                _buildNavigationTile(
                  icon: Icons.headset_mic_outlined,
                  title: isKm ? 'ទាក់ទងផ្នែកជំនួយអតិថិជន' : 'Customer Support Helpline',
                  subtitle: '+855 23 999 888 • Telegram: @AngkorSupport',
                  onTap: () {},
                ),
                const Divider(height: 1, color: AngkorTheme.border),
                _buildNavigationTile(
                  icon: Icons.shield_outlined,
                  title: isKm ? 'គោលការណ៍ឯកជនភាព' : 'Privacy Policy',
                  subtitle: null,
                  onTap: () {},
                ),
                const Divider(height: 1, color: AngkorTheme.border),
                _buildNavigationTile(
                  icon: Icons.description_outlined,
                  title: isKm ? 'លក្ខខណ្ឌប្រើប្រាស់' : 'Terms of Service',
                  subtitle: null,
                  onTap: () {},
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Version info
          Center(
            child: Column(
              children: [
                Text(
                  'ANGKOR v1.0.0-mvp (Build 20261108)',
                  style: AngkorTheme.khmerTextTheme().labelSmall?.copyWith(
                        color: AngkorTheme.gray,
                        fontFamily: 'monospace',
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  isKm ? 'កម្ពុជា, តភ្ជាប់។' : 'Cambodia, connected.',
                  style: AngkorTheme.khmerTextTheme().labelSmall?.copyWith(
                        color: AngkorTheme.gray,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: AngkorTheme.khmerTextTheme().labelMedium?.copyWith(
            color: AngkorTheme.gray,
            fontWeight: FontWeight.w600,
          ),
    );
  }

  Widget _buildLanguageTile({
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: AngkorTheme.khmerTextTheme().bodyMedium?.copyWith(
                    color: AngkorTheme.dark,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  ),
            ),
            if (isSelected)
              const Icon(Icons.check_circle, size: 20, color: AngkorTheme.dark)
            else
              const SizedBox(width: 20, height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildAddressTile({
    required String label,
    required String address,
    required bool isDefault,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.location_on_outlined, size: 20, color: AngkorTheme.dark),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      label,
                      style: AngkorTheme.khmerTextTheme().bodyMedium?.copyWith(
                            color: AngkorTheme.dark,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    if (isDefault) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AngkorTheme.paleGreen,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Default',
                          style: AngkorTheme.khmerTextTheme().labelSmall?.copyWith(
                                color: AngkorTheme.dark,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  address,
                  style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                        color: AngkorTheme.gray,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavigationTile({
    required IconData icon,
    required String title,
    required String? subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AngkorTheme.dark),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AngkorTheme.khmerTextTheme().bodyMedium?.copyWith(
                          color: AngkorTheme.dark,
                        ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                            color: AngkorTheme.gray,
                            fontSize: 11,
                          ),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, size: 14, color: AngkorTheme.gray),
          ],
        ),
      ),
    );
  }
}

