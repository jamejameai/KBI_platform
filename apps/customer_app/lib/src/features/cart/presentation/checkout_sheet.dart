import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_locale.dart';
import '../../../core/theme/angkor_theme.dart';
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
    await Future.delayed(const Duration(milliseconds: 900));

    if (!mounted) return;
    setState(() => isSubmitting = false);

    ref.read(cartProvider.notifier).clearCart();
    Navigator.of(context).pop();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AngkorTheme.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AngkorTheme.radiusMedium)),
        title: Text(
          strings.isKm ? 'ការកុម្ម៉ង់ត្រូវបានទទួល' : 'Order Received',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AngkorTheme.dark),
        ),
        content: Text(
          strings.isKm 
            ? 'ការកុម្ម៉ង់ #ORD-8822 ត្រូវបានបញ្ជូនទៅកាន់ហាង។ អ្នកអាចតាមដានស្ថានភាពក្នុងទំព័រការកុម្ម៉ង់។' 
            : 'Order #ORD-8822 has been submitted to the merchant. You can track progress under Orders.',
          style: const TextStyle(fontSize: 14, color: AngkorTheme.gray, height: 1.5),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AngkorTheme.dark,
              foregroundColor: AngkorTheme.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall)),
            ),
            child: Text(strings.isKm ? 'យល់ព្រម' : 'Done'),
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
        top: AngkorTheme.space20,
        left: AngkorTheme.space20,
        right: AngkorTheme.space20,
        bottom: MediaQuery.of(context).viewInsets.bottom + AngkorTheme.space24,
      ),
      decoration: const BoxDecoration(
        color: AngkorTheme.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AngkorTheme.radiusLarge)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Sheet Header with Subtle Drag Handle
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
            const SizedBox(height: AngkorTheme.space16),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  strings.checkout,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AngkorTheme.dark),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20, color: AngkorTheme.gray),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: AngkorTheme.space16),

            // Delivery Address Box
            Container(
              padding: const EdgeInsets.all(AngkorTheme.space12),
              decoration: BoxDecoration(
                color: AngkorTheme.lightGray,
                borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
              ),
              child: Row(
                children: [
                  const Icon(Icons.location_on_outlined, color: AngkorTheme.dark, size: 20),
                  const SizedBox(width: AngkorTheme.space12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('BKK1, Street 310, Phnom Penh', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AngkorTheme.dark)),
                        Text('+855 12 345 678', style: TextStyle(color: AngkorTheme.gray, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AngkorTheme.space20),

            // Items List
            Text(isKm ? 'មុខទំនិញ' : 'Items', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: AngkorTheme.dark)),
            const SizedBox(height: AngkorTheme.space8),
            ...cart.items.map((item) => Padding(
              padding: const EdgeInsets.symmetric(vertical: AngkorTheme.space4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${item.quantity}x ${item.product.displayName(isKm)}', style: const TextStyle(fontSize: 13, color: AngkorTheme.dark)),
                  Text(
                    '${item.subtotalKhr.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} ៛ (\$${item.subtotalUsd.toStringAsFixed(2)})',
                    style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: AngkorTheme.dark),
                  ),
                ],
              ),
            )),
            const Divider(color: AngkorTheme.border, height: 28),

            // Payment Method Selector (ANGKOR design: Selected uses paleGreen #DCEBDD & lightGreen border)
            Text(isKm ? 'វិធីទូទាត់' : 'Payment Option', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: AngkorTheme.dark)),
            const SizedBox(height: AngkorTheme.space8),
            InkWell(
              onTap: () => setState(() => paymentMethod = 'cash_on_delivery'),
              borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
              child: Container(
                padding: const EdgeInsets.all(AngkorTheme.space12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
                  border: Border.all(
                    color: paymentMethod == 'cash_on_delivery' ? AngkorTheme.lightGreen : AngkorTheme.border,
                    width: 1,
                  ),
                  color: paymentMethod == 'cash_on_delivery' ? AngkorTheme.paleGreen : AngkorTheme.white,
                ),
                child: Row(
                  children: [
                    Icon(
                      paymentMethod == 'cash_on_delivery' ? Icons.check_circle : Icons.radio_button_unchecked,
                      size: 18,
                      color: paymentMethod == 'cash_on_delivery' ? AngkorTheme.dark : AngkorTheme.gray,
                    ),
                    const SizedBox(width: AngkorTheme.space12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(strings.cashPayment, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AngkorTheme.dark)),
                          Text(strings.cashPaymentDesc, style: const TextStyle(fontSize: 11, color: AngkorTheme.gray)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AngkorTheme.space8),
            InkWell(
              onTap: () => setState(() => paymentMethod = 'direct_khqr'),
              borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
              child: Container(
                padding: const EdgeInsets.all(AngkorTheme.space12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
                  border: Border.all(
                    color: paymentMethod == 'direct_khqr' ? AngkorTheme.lightGreen : AngkorTheme.border,
                    width: 1,
                  ),
                  color: paymentMethod == 'direct_khqr' ? AngkorTheme.paleGreen : AngkorTheme.white,
                ),
                child: Row(
                  children: [
                    Icon(
                      paymentMethod == 'direct_khqr' ? Icons.check_circle : Icons.radio_button_unchecked,
                      size: 18,
                      color: paymentMethod == 'direct_khqr' ? AngkorTheme.dark : AngkorTheme.gray,
                    ),
                    const SizedBox(width: AngkorTheme.space12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(strings.khqrPayment, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AngkorTheme.dark)),
                          Text(strings.khqrPaymentDesc, style: const TextStyle(fontSize: 11, color: AngkorTheme.gray)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AngkorTheme.space16),

            // Financial Summary (Calm light gray container)
            Container(
              padding: const EdgeInsets.all(AngkorTheme.space16),
              decoration: BoxDecoration(
                color: AngkorTheme.lightGray,
                borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(strings.itemsSubtotal, style: const TextStyle(fontSize: 13, color: AngkorTheme.gray)),
                      Text('${cart.itemsSubtotalKhr.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} ៛ (\$${cart.itemsSubtotalUsd.toStringAsFixed(2)})', style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: AngkorTheme.dark)),
                    ],
                  ),
                  const SizedBox(height: AngkorTheme.space4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(strings.deliveryFee, style: const TextStyle(fontSize: 13, color: AngkorTheme.gray)),
                      const Text('3,000 ៛ (\$0.75)', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: AngkorTheme.dark)),
                    ],
                  ),
                  const Divider(color: AngkorTheme.border, height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(strings.totalAmount, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AngkorTheme.dark)),
                      Text(
                        '${cart.totalAmountKhr.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} ៛ (\$${cart.totalAmountUsd.toStringAsFixed(2)})',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AngkorTheme.dark),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AngkorTheme.space20),

            // Primary Dark Button (#171A18, Text White #FFFFFF)
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: isSubmitting || cart.items.isEmpty ? null : () => _handlePlaceOrder(strings),
                child: isSubmitting 
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: AngkorTheme.white, strokeWidth: 2))
                  : Text(isKm ? 'បញ្ជាក់ការកុម្ម៉ង់' : 'Place Order', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
