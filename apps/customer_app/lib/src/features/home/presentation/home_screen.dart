import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_locale.dart';
import '../../../core/theme/app_theme.dart';
import '../../cart/presentation/cart_controller.dart';
import '../../cart/presentation/checkout_sheet.dart';
import '../../catalog/domain/models.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const sampleShop = Shop(
    id: 'shop-1',
    nameKm: 'គុយទាវភ្នំពេញ សាខាបឹងកេងកង',
    nameEn: 'Original Phnom Penh Noodle (BKK1)',
    categoryKm: 'គុយទាវ & បាយ',
    categoryEn: 'Noodles & Rice',
    rating: 4.9,
    distance: '1.2 គ.ម (15-20 នាទី)',
    deliveryFeeKhr: 3000,
    deliveryFeeUsd: 0.75,
    bannerUrl: 'https://images.unsplash.com/photo-1569718212165-3a8278d5f624?w=500',
    products: [
      ProductItem(
        id: 'p-1',
        nameKm: 'គុយទាវសាច់គោពិសេស',
        nameEn: 'Special Beef Noodle',
        priceKhr: 14000,
        priceUsd: 3.50,
        imageUrl: 'https://images.unsplash.com/photo-1569718212165-3a8278d5f624?w=300',
      ),
      ProductItem(
        id: 'p-2',
        nameKm: 'កាហ្វេទឹកដោះគោក្តៅ',
        nameEn: 'Hot Milk Coffee',
        priceKhr: 6000,
        priceUsd: 1.50,
        imageUrl: 'https://images.unsplash.com/photo-1509042239860-f550ce710b93?w=300',
      ),
    ],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(localeProvider);
    final strings = AppStrings(language);
    final isKm = strings.isKm;
    final cart = ref.watch(cartProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(strings.deliverTo, style: const TextStyle(fontSize: 11, color: AppTheme.secondarySlate)),
            const Row(
              children: [
                Icon(Icons.location_on, size: 14, color: AppTheme.primaryTeal),
                SizedBox(width: 4),
                Text('BKK1, Street 310, Phnom Penh', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Text(isKm ? 'EN' : 'ខ្មែរ', style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryTeal)),
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Search Box
          TextField(
            decoration: InputDecoration(
              hintText: strings.searchHint,
              hintStyle: const TextStyle(fontSize: 13, color: AppTheme.secondarySlate),
              prefixIcon: const Icon(Icons.search, color: AppTheme.secondarySlate, size: 20),
              filled: true,
              fillColor: AppTheme.surfaceWhite,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.borderGray),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.borderGray),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Active Order Tracking Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFB2F5EA)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppTheme.primaryTeal,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isKm ? 'ការកុម្ម៉ង់កំពុងដំណើរការ (#ORD-8821)' : 'Active Order (#ORD-8821)',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.primaryTeal),
                        ),
                      ],
                    ),
                    Text(
                      isKm ? '15-20 នាទី' : '15-20 min',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: AppTheme.primaryTeal),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const LinearProgressIndicator(
                  value: 0.65,
                  backgroundColor: Color(0xFFB2F5EA),
                  valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryTeal),
                ),
                const SizedBox(height: 8),
                Text(
                  isKm ? 'អ្នកដឹក (សុខា) កំពុងធ្វើដំណើរទៅកាន់ទីតាំងអ្នក' : 'Driver (Sokha) is heading to your drop-off',
                  style: const TextStyle(fontSize: 12, color: AppTheme.charcoal),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Categories Horizontal Scroll
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildCategoryPill('🍲', strings.foodCategory, true),
                const SizedBox(width: 8),
                _buildCategoryPill('☕', strings.coffeeCategory, false),
                const SizedBox(width: 8),
                _buildCategoryPill('🛒', strings.martCategory, false),
                const SizedBox(width: 8),
                _buildCategoryPill('💊', strings.pharmacyCategory, false),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Zero Commission Policy Notice
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceWhite,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.borderGray),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_user_outlined, color: AppTheme.successGreen, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(strings.zeroCommissionPolicy, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      Text(strings.directPaymentNotice, style: const TextStyle(fontSize: 11, color: AppTheme.secondarySlate)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Featured Shop Card
          Text(
            isKm ? 'ហាងពេញនិយមនៅក្បែរអ្នក' : 'Popular Nearby Shops',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 12),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          sampleShop.displayName(isKm),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('★ 4.9', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF92400E))),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${sampleShop.distance} • ${isKm ? 'ថ្លៃដឹក:' : 'Delivery:'} 3,000 ៛ (\$0.75)',
                    style: const TextStyle(fontSize: 12, color: AppTheme.secondarySlate),
                  ),
                  const Divider(height: 20),

                  // Products in shop
                  ...sampleShop.products.map((p) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.displayName(isKm), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                              Text(p.formattedPrice(), style: const TextStyle(color: AppTheme.primaryTeal, fontWeight: FontWeight.bold, fontSize: 12)),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            ref.read(cartProvider.notifier).addProduct(p);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('${p.displayName(isKm)} ${isKm ? 'ត្រូវបានបន្ថែមទៅកន្ត្រក' : 'added to cart'}'),
                                duration: const Duration(seconds: 1),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            minimumSize: const Size(60, 32),
                          ),
                          child: Text(strings.addToCart, style: const TextStyle(fontSize: 11)),
                        ),
                      ],
                    ),
                  )),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0,
        selectedItemColor: AppTheme.primaryTeal,
        unselectedItemColor: AppTheme.secondarySlate,
        type: BottomNavigationBarType.fixed,
        onTap: (index) {
          if (index == 2) {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => const CheckoutSheet(),
            );
          }
        },
        items: [
          BottomNavigationBarItem(icon: const Icon(Icons.home), label: strings.homeNav),
          BottomNavigationBarItem(icon: const Icon(Icons.explore), label: strings.exploreNav),
          BottomNavigationBarItem(
            icon: Badge(
              label: Text(cart.items.length.toString()),
              isLabelVisible: cart.items.isNotEmpty,
              child: const Icon(Icons.shopping_cart),
            ),
            label: strings.cartNav,
          ),
          BottomNavigationBarItem(icon: const Icon(Icons.receipt_long), label: strings.ordersNav),
          BottomNavigationBarItem(icon: const Icon(Icons.person), label: strings.accountNav),
        ],
      ),
    );
  }

  Widget _buildCategoryPill(String icon, String label, bool isSelected) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: isSelected ? AppTheme.primaryTeal : AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isSelected ? AppTheme.primaryTeal : AppTheme.borderGray),
      ),
      child: Row(
        children: [
          Text(icon, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isSelected ? AppTheme.surfaceWhite : AppTheme.charcoal,
            ),
          ),
        ],
      ),
    );
  }
}
