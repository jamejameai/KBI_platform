import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_locale.dart';
import '../../../core/theme/angkor_theme.dart';
import '../../cart/presentation/cart_controller.dart';
import '../../cart/presentation/checkout_sheet.dart';
import '../../catalog/domain/models.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int selectedCategoryIndex = 0;

  static const sampleShop = Shop(
    id: 'shop-1',
    nameKm: 'គុយទាវភ្នំពេញ សាខាបឹងកេងកង',
    nameEn: 'Original Phnom Penh Noodle (BKK1)',
    categoryKm: 'អាហារ & គុយទាវ',
    categoryEn: 'Noodles & Rice',
    rating: 4.9,
    distance: '1.2 km • 15–20 min',
    deliveryFeeKhr: 3000,
    deliveryFeeUsd: 0.75,
    bannerUrl: '',
    products: [
      ProductItem(
        id: 'p-1',
        nameKm: 'គុយទាវសាច់គោពិសេស',
        nameEn: 'Special Beef Noodle',
        priceKhr: 14000,
        priceUsd: 3.50,
        imageUrl: '',
      ),
      ProductItem(
        id: 'p-2',
        nameKm: 'កាហ្វេទឹកដោះគោក្តៅ',
        nameEn: 'Hot Milk Coffee',
        priceKhr: 6000,
        priceUsd: 1.50,
        imageUrl: '',
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(localeProvider);
    final strings = AppStrings(language);
    final isKm = strings.isKm;
    final cart = ref.watch(cartProvider);

    final categories = [
      strings.foodCategory,
      strings.coffeeCategory,
      strings.martCategory,
      strings.pharmacyCategory,
    ];

    return Scaffold(
      backgroundColor: AngkorTheme.white,
      appBar: AppBar(
        backgroundColor: AngkorTheme.white,
        scrolledUnderElevation: 0,
        elevation: 0,
        titleSpacing: AngkorTheme.space16,
        title: Row(
          children: [
            // ANGKOR Official Brand Mark
            ClipRRect(
              borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
              child: Image.asset(
                'assets/images/angkor_logo.jpg',
                width: 30,
                height: 30,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  width: 30,
                  height: 30,
                  color: AngkorTheme.dark,
                  alignment: Alignment.center,
                  child: const Text('A', style: TextStyle(color: AngkorTheme.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
            const SizedBox(width: AngkorTheme.space12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      strings.brandName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AngkorTheme.dark,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(width: AngkorTheme.space8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AngkorTheme.paleGreen,
                        borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
                      ),
                      child: Text(
                        strings.tagline,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: AngkorTheme.dark,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 1),
                const Text(
                  'BKK1, Street 310, Phnom Penh',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: AngkorTheme.gray,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
            style: TextButton.styleFrom(
              foregroundColor: AngkorTheme.dark,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(40, 36),
            ),
            child: Text(
              isKm ? 'EN' : 'ខ្មែរ',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
          const SizedBox(width: AngkorTheme.space8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: AngkorTheme.space16, vertical: AngkorTheme.space12),
        children: [
          // 1. Search Bar (Subtle, Apple-like #F3F5F3 fill, zero heavy borders)
          TextField(
            style: const TextStyle(fontSize: 14, color: AngkorTheme.dark),
            decoration: InputDecoration(
              hintText: strings.searchHint,
              prefixIcon: const Icon(Icons.search, size: 20, color: AngkorTheme.gray),
              suffixIcon: const Icon(Icons.tune, size: 18, color: AngkorTheme.gray),
            ),
          ),
          const SizedBox(height: AngkorTheme.space16),

          // 2. Active Order Notice (Calm, content-first status without garish colors)
          Container(
            padding: const EdgeInsets.all(AngkorTheme.space12),
            decoration: BoxDecoration(
              color: AngkorTheme.lightGray,
              borderRadius: BorderRadius.circular(AngkorTheme.radiusMedium),
              border: Border.all(color: AngkorTheme.border, width: 1),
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
                            color: AngkorTheme.lightGreen,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: AngkorTheme.space8),
                        Text(
                          isKm ? 'ការកុម្ម៉ង់កំពុងដំណើរការ (#ORD-8821)' : 'Order in progress (#ORD-8821)',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AngkorTheme.dark),
                        ),
                      ],
                    ),
                    const Text(
                      '15–20 min',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AngkorTheme.gray),
                    ),
                  ],
                ),
                const SizedBox(height: AngkorTheme.space8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: const LinearProgressIndicator(
                    value: 0.7,
                    minHeight: 4,
                    backgroundColor: AngkorTheme.border,
                    valueColor: AlwaysStoppedAnimation<Color>(AngkorTheme.lightGreen),
                  ),
                ),
                const SizedBox(height: AngkorTheme.space8),
                Text(
                  isKm ? 'អ្នកដឹកជញ្ជូនកំពុងធ្វើដំណើរទៅកាន់ទីតាំងអ្នក' : 'Driver in transit to destination.',
                  style: const TextStyle(fontSize: 12, color: AngkorTheme.gray),
                ),
              ],
            ),
          ),
          const SizedBox(height: AngkorTheme.space20),

          // 3. Category Filter Selector (Subtle pale green accent when selected)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(categories.length, (index) {
                final isSelected = selectedCategoryIndex == index;
                return Padding(
                  padding: const EdgeInsets.only(right: AngkorTheme.space8),
                  child: InkWell(
                    onTap: () => setState(() => selectedCategoryIndex = index),
                    borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected ? AngkorTheme.paleGreen : AngkorTheme.lightGray,
                        borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
                        border: Border.all(
                          color: isSelected ? AngkorTheme.lightGreen : Colors.transparent,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        categories[index],
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                          color: AngkorTheme.dark,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: AngkorTheme.space24),

          // 4. Section Title
          Text(
            isKm ? 'ហាងនៅក្បែរអ្នក' : 'Nearby Merchants',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AngkorTheme.dark,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: AngkorTheme.space12),

          // 5. Merchant & Items List (Whitespace & 1px borders, zero heavy card styling)
          Container(
            decoration: BoxDecoration(
              color: AngkorTheme.white,
              borderRadius: BorderRadius.circular(AngkorTheme.radiusMedium),
              border: Border.all(color: AngkorTheme.border, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Merchant Header
                Padding(
                  padding: const EdgeInsets.all(AngkorTheme.space16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sampleShop.displayName(isKm),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AngkorTheme.dark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${sampleShop.distance} • ${isKm ? 'ថ្លៃដឹក:' : 'Delivery:'} 3,000 ៛ (\$0.75)',
                              style: const TextStyle(fontSize: 12, color: AngkorTheme.gray),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AngkorTheme.lightGray,
                          borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
                        ),
                        child: const Text(
                          '4.9',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AngkorTheme.dark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(color: AngkorTheme.border),

                // Products List
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: sampleShop.products.length,
                  separatorBuilder: (_, _) => const Divider(color: AngkorTheme.border),
                  itemBuilder: (context, index) {
                    final product = sampleShop.products[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AngkorTheme.space16,
                        vertical: AngkorTheme.space12,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  product.displayName(isKm),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: AngkorTheme.dark,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  product.formattedPrice(),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w400,
                                    color: AngkorTheme.gray,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Secondary Apple-style flat Add Button
                          OutlinedButton(
                            onPressed: () {
                              ref.read(cartProvider.notifier).addProduct(product);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  behavior: SnackBarBehavior.floating,
                                  backgroundColor: AngkorTheme.dark,
                                  content: Text(
                                    '${product.displayName(isKm)} ${isKm ? 'បានបន្ថែមទៅកន្ត្រក' : 'added to cart'}',
                                    style: const TextStyle(color: AngkorTheme.white, fontSize: 13),
                                  ),
                                  duration: const Duration(seconds: 1),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              backgroundColor: AngkorTheme.lightGray,
                              side: BorderSide.none,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              minimumSize: const Size(64, 34),
                            ),
                            child: Text(
                              strings.addToCart,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AngkorTheme.dark),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AngkorTheme.space24),

          // 6. Policy Notice (Subtle, informative footer)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AngkorTheme.space12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  strings.zeroCommissionPolicy,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AngkorTheme.dark),
                ),
                const SizedBox(height: 2),
                Text(
                  strings.directPaymentNotice,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, color: AngkorTheme.gray),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AngkorTheme.white,
          border: Border(top: BorderSide(color: AngkorTheme.border, width: 1)),
        ),
        child: BottomNavigationBar(
          currentIndex: 0,
          backgroundColor: AngkorTheme.white,
          elevation: 0,
          selectedItemColor: AngkorTheme.dark,
          unselectedItemColor: AngkorTheme.gray,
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
            BottomNavigationBarItem(
              icon: const Icon(Icons.home_outlined, size: 22),
              activeIcon: const Icon(Icons.home, size: 22),
              label: strings.homeNav,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.explore_outlined, size: 22),
              activeIcon: const Icon(Icons.explore, size: 22),
              label: strings.exploreNav,
            ),
            BottomNavigationBarItem(
              icon: Badge(
                label: Text(cart.items.length.toString()),
                isLabelVisible: cart.items.isNotEmpty,
                backgroundColor: AngkorTheme.dark,
                textColor: AngkorTheme.white,
                child: const Icon(Icons.shopping_bag_outlined, size: 22),
              ),
              activeIcon: const Icon(Icons.shopping_bag, size: 22),
              label: strings.cartNav,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.receipt_outlined, size: 22),
              activeIcon: const Icon(Icons.receipt, size: 22),
              label: strings.ordersNav,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.person_outline, size: 22),
              activeIcon: const Icon(Icons.person, size: 22),
              label: strings.accountNav,
            ),
          ],
        ),
      ),
    );
  }
}
