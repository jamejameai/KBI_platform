import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_locale.dart';
import '../../../core/theme/angkor_theme.dart';

class PastOrder {
  final String orderNumber;
  final String merchantName;
  final String date;
  final String status;
  final int totalKhr;
  final double totalUsd;
  final List<String> items;

  const PastOrder({
    required this.orderNumber,
    required this.merchantName,
    required this.date,
    required this.status,
    required this.totalKhr,
    required this.totalUsd,
    required this.items,
  });
}

class OrderHistoryScreen extends ConsumerWidget {
  const OrderHistoryScreen({super.key});

  static const List<PastOrder> mockOrders = [
    PastOrder(
      orderNumber: 'ORD-20261108-9914',
      merchantName: 'គុយទាវភ្នំពេញ សាខាបឹងកេងកង',
      date: '8 Nov 2026 • 12:30 PM',
      status: 'completed',
      totalKhr: 23000,
      totalUsd: 5.75,
      items: ['1x Special Beef Noodle', '1x Hot Milk Coffee'],
    ),
    PastOrder(
      orderNumber: 'ORD-20261106-8802',
      merchantName: 'កាហ្វេត្នោតខ្មែរ (BKK1)',
      date: '6 Nov 2026 • 09:15 AM',
      status: 'completed',
      totalKhr: 12000,
      totalUsd: 3.00,
      items: ['2x Iced Americano'],
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(localeProvider);
    final strings = AppStrings(language);
    final isKm = strings.isKm;

    return Scaffold(
      backgroundColor: AngkorTheme.white,
      appBar: AppBar(
        title: Text(strings.ordersNav),
        backgroundColor: AngkorTheme.white,
        scrolledUnderElevation: 0,
        elevation: 0,
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(AngkorTheme.space16),
        itemCount: mockOrders.length,
        separatorBuilder: (_, _) => const SizedBox(height: AngkorTheme.space12),
        itemBuilder: (context, index) {
          final order = mockOrders[index];
          return Container(
            padding: const EdgeInsets.all(AngkorTheme.space16),
            decoration: BoxDecoration(
              color: AngkorTheme.white,
              borderRadius: BorderRadius.circular(AngkorTheme.radiusMedium),
              border: Border.all(color: AngkorTheme.border, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      order.merchantName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AngkorTheme.dark,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AngkorTheme.paleGreen,
                        borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
                      ),
                      child: Text(
                        isKm ? 'បានបញ្ចប់' : 'Completed',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AngkorTheme.dark,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AngkorTheme.space4),
                Text(
                  '${order.orderNumber} • ${order.date}',
                  style: const TextStyle(fontSize: 12, color: AngkorTheme.gray),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AngkorTheme.space8),
                  child: Divider(color: AngkorTheme.border),
                ),
                ...order.items.map((item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    item,
                    style: const TextStyle(fontSize: 13, color: AngkorTheme.dark),
                  ),
                )),
                const SizedBox(height: AngkorTheme.space8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${order.totalKhr.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} ៛ (\$${order.totalUsd.toStringAsFixed(2)})',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AngkorTheme.dark),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AngkorTheme.dark,
                            content: Text(
                              isKm ? 'ទំនិញត្រូវបានបន្ថែមទៅកន្ត្រកសារជាថ្មី' : 'Items re-added to cart',
                              style: const TextStyle(color: AngkorTheme.white),
                            ),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AngkorTheme.lightGray,
                        side: BorderSide.none,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        minimumSize: const Size(60, 32),
                      ),
                      child: Text(
                        isKm ? 'កុម្ម៉ង់ម្តងទៀត' : 'Reorder',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AngkorTheme.dark),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

