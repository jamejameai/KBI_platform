import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_locale.dart';
import '../../../core/theme/app_theme.dart';
import 'cart_controller.dart';

class CheckoutSheet extends ConsumerStatefulWidget {
  const CheckoutSheet({super.key});

  @override
  ConsumerState<CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends ConsumerState<CheckoutSheet> {
  String paymentMethod = 'cash_on_delivery';
  final notesController = TextEditingController();
  bool isSubmitting = false;

  @override
  void dispose() {
    notesController.dispose();
    super.dispose();
  }

  void _handlePlaceOrder(AppStrings strings) async {
    setState(() => isSubmitting = true);
    await Future.delayed(const Duration(milliseconds: 1200)); // Simulate RPC response

    if (!mounted) return;
    setState(() => isSubmitting = false);

    ref.read(cartProvider.notifier).clearCart();
    Navigator.of(context).pop();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.check_circle, color: AppTheme.successGreen, size: 28),
            const SizedBox(width: 8),
            Text(strings.isKm ? 'បានកុម្ម៉ង់ជោគជ័យ!' : 'Order Placed!'),
          ],
        ),
        content: Text(
          strings.isKm 
            ? 'ការកុម្ម៉ង់លេខ #ORD-8822 ត្រូវបានបញ្ជូនទៅកាន់ហាងរួចរាល់។ ហាងនឹងចាប់ផ្តើមចម្អិនក្នុងពេលបន្តិចទៀតនេះ។' 
            : 'Order #ORD-8822 has been sent to the merchant and will be prepared shortly.',
          style: const TextStyle(height: 1.5),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(strings.isKm ? 'តាមដានការកុម្ម៉ង់' : 'Track Order'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(localeProvider);
    final strings = AppStrings(language);
    final isKm = strings.isKm;
    final cart = ref.watch(cartProvider);

    return Container(
      padding: EdgeInsets.only(
        top: 20,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      decoration: const BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isKm ? 'ព័ត៌មានផ្ទៀងផ្ទាត់ការកុម្ម៉ង់' : 'Order Confirmation',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Delivery Address Box
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.backgroundLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderGray),
              ),
              child: const Row(
                children: [
                  Icon(Icons.location_on, color: AppTheme.primaryTeal, size: 22),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('BKK1, Street 310, Phnom Penh', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        Text('+855 12 345 678 (Customer)', style: TextStyle(color: AppTheme.secondarySlate, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Items List
            Text(isKm ? 'មុខទំនិញក្នុងកន្ត្រក' : 'Cart Items', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            ...cart.items.map((item) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${item.quantity}x ${item.product.displayName(isKm)}', style: const TextStyle(fontSize: 13)),
                  Text(
                    '${item.subtotalKhr.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} ៛ (\$${item.subtotalUsd.toStringAsFixed(2)})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ],
              ),
            )),
            const Divider(height: 24),

            // Payment Method Selector
            Text(isKm ? 'វិធីសាស្រ្តបង់ប្រាក់' : 'Payment Method', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            InkWell(
              onTap: () => setState(() => paymentMethod = 'cash_on_delivery'),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: paymentMethod == 'cash_on_delivery' ? AppTheme.primaryTeal : AppTheme.borderGray,
                    width: paymentMethod == 'cash_on_delivery' ? 2 : 1,
                  ),
                  color: paymentMethod == 'cash_on_delivery' ? AppTheme.primaryLight : AppTheme.surfaceWhite,
                ),
                child: Row(
                  children: [
                    Icon(
                      paymentMethod == 'cash_on_delivery' ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: paymentMethod == 'cash_on_delivery' ? AppTheme.primaryTeal : AppTheme.secondarySlate,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(isKm ? '💵 បង់ប្រាក់សុទ្ធពេលទំនិញមកដល់' : '💵 Cash on Delivery', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          Text(isKm ? 'បង់ប្រាក់ផ្ទាល់ទៅកាន់អ្នកដឹកជញ្ជូន' : 'Pay direct cash to driver', style: const TextStyle(fontSize: 11, color: AppTheme.secondarySlate)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: () => setState(() => paymentMethod = 'direct_khqr'),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: paymentMethod == 'direct_khqr' ? AppTheme.primaryTeal : AppTheme.borderGray,
                    width: paymentMethod == 'direct_khqr' ? 2 : 1,
                  ),
                  color: paymentMethod == 'direct_khqr' ? AppTheme.primaryLight : AppTheme.surfaceWhite,
                ),
                child: Row(
                  children: [
                    Icon(
                      paymentMethod == 'direct_khqr' ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: paymentMethod == 'direct_khqr' ? AppTheme.primaryTeal : AppTheme.secondarySlate,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(isKm ? '📱 ស្កេនទូទាត់ KHQR (Bakong)' : '📱 Direct KHQR / Bakong Scan', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          Text(isKm ? 'ស្កេន QR ផ្ទាល់ជាមួយអ្នកដឹក (គ្មានកាត់កម្រៃ)' : 'Scan direct to driver without escrow', style: const TextStyle(fontSize: 11, color: AppTheme.secondarySlate)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Financial Summary
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.primaryLight,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(strings.itemsSubtotal, style: const TextStyle(fontSize: 12)),
                      Text('${cart.itemsSubtotalKhr.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} ៛ (\$${cart.itemsSubtotalUsd.toStringAsFixed(2)})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(strings.deliveryFee, style: const TextStyle(fontSize: 12)),
                      Text('3,000 ៛ (\$0.75)', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(isKm ? 'កម្រៃសេវាវេទិកា' : 'Platform Fee', style: const TextStyle(fontSize: 12, color: AppTheme.primaryTeal)),
                      const Text('0 ៛ (\$0.00)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.successGreen)),
                    ],
                  ),
                  const Divider(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(strings.totalAmount, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                      Text(
                        '${cart.totalAmountKhr.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} ៛ (\$${cart.totalAmountUsd.toStringAsFixed(2)})',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.primaryTeal),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: isSubmitting || cart.items.isEmpty ? null : () => _handlePlaceOrder(strings),
                child: isSubmitting 
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Text(isKm ? 'បញ្ជាក់ការកុម្ម៉ង់ឥឡូវនេះ' : 'Confirm & Place Order', style: const TextStyle(fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

