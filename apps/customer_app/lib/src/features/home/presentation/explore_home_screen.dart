import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/components/angkor_components.dart';
import '../../../core/i18n/app_locale.dart';
import '../../../core/theme/angkor_theme.dart';
import '../../cart/presentation/cart_controller.dart';
import '../../cart/presentation/checkout_sheet.dart';
import '../../catalog/domain/models.dart';
import '../../tracking/presentation/delivery_tracking_screen.dart';

class ExploreHomeScreen extends ConsumerStatefulWidget {
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenOrders;

  const ExploreHomeScreen({
    super.key,
    required this.onOpenProfile,
    required this.onOpenOrders,
  });

  @override
  ConsumerState<ExploreHomeScreen> createState() => _ExploreHomeScreenState();
}

class _ExploreHomeScreenState extends ConsumerState<ExploreHomeScreen> {
  bool isDeliveryCatalogVisible = false;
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
      ProductItem(
        id: 'p-3',
        nameKm: 'បាយសាច់ជ្រូកអាំង',
        nameEn: 'Grilled Pork with Rice',
        priceKhr: 10000,
        priceUsd: 2.50,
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

    return Scaffold(
      backgroundColor: AngkorTheme.white,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          children: [
            // 1. Top Header: "Good Morning / Explore Cambodia" + Profile Avatar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isKm ? 'អរុណសួស្តី' : 'Good Morning',
                      style: AngkorTheme.khmerTextTheme().labelSmall?.copyWith(
                            color: AngkorTheme.gray,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isKm ? 'រុករកកម្ពុជា' : 'Explore Cambodia',
                      style: AngkorTheme.khmerTextTheme().titleMedium?.copyWith(
                            color: AngkorTheme.dark,
                            fontWeight: FontWeight.w700,
                            fontSize: 22,
                            letterSpacing: -0.5,
                          ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: widget.onOpenProfile,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.asset(
                      'assets/images/avatar_sophy.png',
                      width: 38,
                      height: 38,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(
                          color: AngkorTheme.lightGray,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.person_outline, size: 20, color: AngkorTheme.dark),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // 2. Search Field ("Search anything...")
            AngkorSearchField(
              hintText: isKm ? 'ស្វែងរកអ្វីៗគ្រប់យ៉ាង...' : 'Search anything...',
              onTap: () {
                setState(() => isDeliveryCatalogVisible = true);
              },
            ),
            const SizedBox(height: 20),

            // 3. Featured Destination Photographic Banner (Angkor Wat)
            GestureDetector(
              onTap: () {
                _showDestinationModal(context, isKm, 'Angkor Wat', 'Siem Reap, Cambodia');
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.asset(
                  'assets/images/featured_angkor_wat.png',
                  width: double.infinity,
                  height: 180,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    height: 180,
                    color: AngkorTheme.lightGray,
                    alignment: Alignment.center,
                    child: const Icon(Icons.image_outlined, size: 40, color: AngkorTheme.gray),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),

            // 4. Service Shortcuts (Delivery, Ride, Bus, Stay)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                AngkorServiceShortcut(
                  icon: Icons.inventory_2_outlined,
                  label: isKm ? 'ដឹកជញ្ជូន' : 'Delivery',
                  isActive: true,
                  onTap: () {
                    setState(() {
                      isDeliveryCatalogVisible = !isDeliveryCatalogVisible;
                    });
                  },
                ),
                AngkorServiceShortcut(
                  icon: Icons.directions_car_outlined,
                  label: isKm ? 'ធ្វើដំណើរ' : 'Ride',
                  isActive: false,
                  onTap: () => _showComingSoon(context, isKm ? 'សេវាកម្មធ្វើដំណើរ (Ride)' : 'Ride Service'),
                ),
                AngkorServiceShortcut(
                  icon: Icons.directions_bus_outlined,
                  label: isKm ? 'ឡានក្រុង' : 'Bus',
                  isActive: false,
                  onTap: () => _showComingSoon(context, isKm ? 'កក់សំបុត្រឡានក្រុង (Bus)' : 'Bus Service'),
                ),
                AngkorServiceShortcut(
                  icon: Icons.hotel_outlined,
                  label: isKm ? 'ស្នាក់នៅ' : 'Stay',
                  isActive: false,
                  onTap: () => _showComingSoon(context, isKm ? 'សណ្ឋាគារ & កន្លែងស្នាក់នៅ (Stay)' : 'Stay Service'),
                ),
              ],
            ),
            const SizedBox(height: 26),

            // 5. Active Order Banner (Direct Link to Screen 03 Live Tracking)
            InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const DeliveryTrackingScreen(),
                  ),
                );
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AngkorTheme.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AngkorTheme.border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AngkorTheme.green,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isKm ? 'ការកុម្ម៉ង់កំពុងដំណើរការ (#ORD-8821)' : 'Order in progress (#ORD-8821)',
                            style: AngkorTheme.khmerTextTheme().labelMedium?.copyWith(
                                  color: AngkorTheme.dark,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isKm ? 'អ្នកដឹកជញ្ជូនកំពុងធ្វើដំណើរ • ១២ នាទី' : 'Driver on the way • 12 min',
                            style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                                  color: AngkorTheme.gray,
                                  fontSize: 11,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios,
                      size: 14,
                      color: AngkorTheme.gray,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 26),

            // 6. Discover Cambodia Section (Horizontal Photographic Cards)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isKm ? 'ស្វែងយល់ពីកម្ពុជា' : 'Discover Cambodia',
                  style: AngkorTheme.khmerTextTheme().titleSmall?.copyWith(
                        color: AngkorTheme.dark,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                ),
                TextButton(
                  onPressed: () {},
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(50, 30),
                  ),
                  child: Text(
                    isKm ? 'មើលទាំងអស់' : 'See all',
                    style: AngkorTheme.khmerTextTheme().labelSmall?.copyWith(
                          color: AngkorTheme.gray,
                          fontSize: 12,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 130,
              child: ListView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                children: [
                  AngkorDestinationCard(
                    imagePath: 'assets/images/discover_bokor.png',
                    title: isKm ? 'ឧទ្យានជាតិបូកគោ' : 'Bokor Mountain',
                    subtitle: isKm ? 'កំពត' : 'Kampot',
                    width: 140,
                    height: 130,
                    onTap: () => _showDestinationModal(context, isKm, 'Bokor Mountain', 'Kampot, Cambodia'),
                  ),
                  const SizedBox(width: 12),
                  AngkorDestinationCard(
                    imagePath: 'assets/images/discover_temple.png',
                    title: isKm ? 'ប្រាសាទបាយ័ន' : 'Bayon Temple',
                    subtitle: isKm ? 'សៀមរាប' : 'Siem Reap',
                    width: 140,
                    height: 130,
                    onTap: () => _showDestinationModal(context, isKm, 'Bayon Temple', 'Siem Reap, Cambodia'),
                  ),
                  const SizedBox(width: 12),
                  AngkorDestinationCard(
                    imagePath: 'assets/images/featured_angkor_wat.png',
                    title: isKm ? 'ប្រាសាទអង្គរវត្ត' : 'Angkor Wat',
                    subtitle: isKm ? 'សៀមរាប' : 'Siem Reap',
                    width: 140,
                    height: 130,
                    onTap: () => _showDestinationModal(context, isKm, 'Angkor Wat', 'Siem Reap, Cambodia'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // 7. Delivery MVP Marketplace Catalog Section
            if (isDeliveryCatalogVisible) ...[
              const Divider(color: AngkorTheme.border),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isKm ? 'ហាង និងភោជនីយដ្ឋានជិតអ្នក' : 'Merchants Near You',
                    style: AngkorTheme.khmerTextTheme().titleSmall?.copyWith(
                          color: AngkorTheme.dark,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20, color: AngkorTheme.gray),
                    onPressed: () => setState(() => isDeliveryCatalogVisible = false),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Shop Card
              Container(
                decoration: BoxDecoration(
                  color: AngkorTheme.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AngkorTheme.border),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            isKm ? sampleShop.nameKm : sampleShop.nameEn,
                            style: AngkorTheme.khmerTextTheme().titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AngkorTheme.lightGray,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.star, size: 14, color: Colors.amber),
                              const SizedBox(width: 4),
                              Text(
                                sampleShop.rating.toString(),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${sampleShop.distance} • ${isKm ? 'ថ្លៃដឹក:' : 'Delivery:'} 3,000 ៛ (\$0.75)',
                      style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                            color: AngkorTheme.gray,
                            fontSize: 12,
                          ),
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1, color: AngkorTheme.border),
                    const SizedBox(height: 14),

                    // Products
                    ...sampleShop.products.map(
                      (p) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isKm ? p.nameKm : p.nameEn,
                                    style: AngkorTheme.khmerTextTheme().bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    p.formattedPrice(),
                                    style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                                          color: AngkorTheme.gray,
                                          fontSize: 12,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            ElevatedButton(
                              onPressed: () {
                                ref.read(cartProvider.notifier).addProduct(p);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('${isKm ? p.nameKm : p.nameEn} +1'),
                                    duration: const Duration(milliseconds: 900),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AngkorTheme.lightGray,
                                foregroundColor: AngkorTheme.dark,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: Text(
                                isKm ? 'បន្ថែម' : 'Add',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],

            // 8. 0% Commission Direct Settlement Transparency Footer
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  children: [
                    Text(
                      isKm ? 'គោលការណ៍កម្រៃសេវា 0%' : '0% Commission Policy',
                      style: AngkorTheme.khmerTextTheme().labelSmall?.copyWith(
                            color: AngkorTheme.dark,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isKm
                          ? 'ការទូទាត់ផ្ទាល់រវាងអតិថិជន ហាង និងអ្នកដឹកជញ្ជូន'
                          : 'Direct peer-to-peer payment between customer, merchant, and driver.',
                      textAlign: TextAlign.center,
                      style: AngkorTheme.khmerTextTheme().labelSmall?.copyWith(
                            color: AngkorTheme.gray,
                            fontSize: 11,
                          ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
      // Floating Cart Checkout Bar
      bottomSheet: cart.items.isNotEmpty
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: AngkorTheme.white,
                border: const Border(top: BorderSide(color: AngkorTheme.border)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${cart.totalItems} ${isKm ? 'មុខទំនិញ' : 'items'}',
                          style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                                color: AngkorTheme.gray,
                                fontSize: 12,
                              ),
                        ),
                        Text(
                          cart.formattedTotal,
                          style: AngkorTheme.khmerTextTheme().titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                        ),
                      ],
                    ),
                    ElevatedButton(
                      onPressed: () {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const CheckoutSheet(),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AngkorTheme.dark,
                        foregroundColor: AngkorTheme.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        isKm ? 'ទូទាត់ប្រាក់' : 'Checkout',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }

  void _showComingSoon(BuildContext context, String serviceName) {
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
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AngkorTheme.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              serviceName,
              style: AngkorTheme.khmerTextTheme().titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'សេវាកម្មនេះនឹងបើកដំណើរការនៅក្នុងដំណាក់កាលបន្ទាប់។ បច្ចុប្បន្ន ANGKOR ផ្តោតលើសេវាកម្មដឹកជញ្ជូនម្ហូប និងទំនិញ (Delivery MVP) ជាមួយកម្រៃជើងសារ 0%។',
              textAlign: TextAlign.center,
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
                child: const Text('យល់ព្រម'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDestinationModal(BuildContext context, bool isKm, String name, String location) {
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
              name,
              style: AngkorTheme.khmerTextTheme().titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              location,
              style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
                    color: AngkorTheme.gray,
                  ),
            ),
            const SizedBox(height: 16),
            Text(
              isKm
                  ? 'រៀបចំដំណើរកម្សាន្ត និងស្វែងរកបទពិសោធន៍ដ៏អស្ចារ្យនៅក្នុងប្រទេសកម្ពុជាជាមួយ ANGKOR។'
                  : 'Experience the cultural heritage and destinations of Cambodia with ANGKOR.',
              style: AngkorTheme.khmerTextTheme().bodySmall?.copyWith(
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
