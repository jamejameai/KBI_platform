import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_locale.dart';
import '../../../core/theme/angkor_theme.dart';
import '../domain/job_model.dart';

class DriverStateNotifier extends Notifier<DeliveryAssignment?> {
  @override
  DeliveryAssignment? build() => null;

  void acceptJob(DeliveryAssignment job) {
    state = job;
  }

  void progressStep() {
    if (state == null) return;
    switch (state!.currentStep) {
      case DriverDeliveryStep.headingToMerchant:
        state = _copy(state!, DriverDeliveryStep.atMerchant);
        break;
      case DriverDeliveryStep.atMerchant:
        state = _copy(state!, DriverDeliveryStep.pickedUp);
        break;
      case DriverDeliveryStep.pickedUp:
        state = _copy(state!, DriverDeliveryStep.arrivedCustomer);
        break;
      case DriverDeliveryStep.arrivedCustomer:
        state = null; // Completed!
        break;
      case DriverDeliveryStep.delivered:
        state = null;
        break;
    }
  }

  DeliveryAssignment _copy(DeliveryAssignment s, DriverDeliveryStep step) {
    return DeliveryAssignment(
      id: s.id,
      orderNumber: s.orderNumber,
      merchantName: s.merchantName,
      merchantAddress: s.merchantAddress,
      customerName: s.customerName,
      customerPhone: s.customerPhone,
      dropoffAddress: s.dropoffAddress,
      distance: s.distance,
      deliveryFeeKhr: s.deliveryFeeKhr,
      deliveryFeeUsd: s.deliveryFeeUsd,
      productCostKhr: s.productCostKhr,
      productCostUsd: s.productCostUsd,
      currentStep: step,
    );
  }
}

final activeJobProvider = NotifierProvider<DriverStateNotifier, DeliveryAssignment?>(DriverStateNotifier.new);

class JobsScreen extends ConsumerStatefulWidget {
  const JobsScreen({super.key});

  @override
  ConsumerState<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends ConsumerState<JobsScreen> {
  bool isOnline = true;

  static const sampleIncomingJob = DeliveryAssignment(
    id: 'job-101',
    orderNumber: 'ORD-20261108-9914',
    merchantName: 'គុយទាវភ្នំពេញ សាខាបឹងកេងកង',
    merchantAddress: 'ផ្លូវ 310, បឹងកេងកង 1',
    customerName: 'សុខ ជា (Sok Chea)',
    customerPhone: '+855 12 345 678',
    dropoffAddress: 'ផ្ទះ 45, ផ្លូវ 288, បឹងកេងកង 2',
    distance: '2.4 km • 15 min',
    deliveryFeeKhr: 5000,
    deliveryFeeUsd: 1.25,
    productCostKhr: 20000,
    productCostUsd: 5.00,
  );

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(localeProvider);
    final strings = DriverStrings(language);
    final isKm = strings.isKm;
    final activeJob = ref.watch(activeJobProvider);

    return Scaffold(
      backgroundColor: AngkorTheme.white,
      appBar: AppBar(
        backgroundColor: AngkorTheme.white,
        scrolledUnderElevation: 0,
        elevation: 0,
        titleSpacing: AngkorTheme.space16,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
              child: Image.asset(
                'assets/images/angkor_logo.jpg',
                width: 30,
                height: 30,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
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
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: AngkorTheme.dark),
                    ),
                    const SizedBox(width: AngkorTheme.space8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: isOnline ? AngkorTheme.paleGreen : AngkorTheme.lightGray,
                        borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
                      ),
                      child: Text(
                        isOnline ? strings.online : strings.offline,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: isOnline ? AngkorTheme.dark : AngkorTheme.gray,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 1),
                const Text(
                  'Driver ID: #DRV-102 • Sokha',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: AngkorTheme.gray),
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
          Switch(
            value: isOnline,
            activeTrackColor: AngkorTheme.lightGreen,
            thumbColor: WidgetStateProperty.resolveWith<Color>(
              (states) => states.contains(WidgetState.selected) ? AngkorTheme.dark : AngkorTheme.gray,
            ),
            onChanged: (val) => setState(() => isOnline = val),
          ),
          const SizedBox(width: AngkorTheme.space8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: AngkorTheme.space16, vertical: AngkorTheme.space12),
        children: [
          // 1. Earnings Overview (Minimalist Apple-style summary)
          Container(
            padding: const EdgeInsets.all(AngkorTheme.space16),
            decoration: BoxDecoration(
              color: AngkorTheme.lightGray,
              borderRadius: BorderRadius.circular(AngkorTheme.radiusMedium),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strings.todayEarnings, style: const TextStyle(fontSize: 12, color: AngkorTheme.gray)),
                    const SizedBox(height: 4),
                    const Text(
                      '45,000 ៛ (\$11.25)',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: AngkorTheme.dark),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AngkorTheme.white,
                    borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
                    border: Border.all(color: AngkorTheme.border),
                  ),
                  child: Text(
                    isKm ? '៩ ជើងដឹក' : '9 Trips',
                    style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12, color: AngkorTheme.dark),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AngkorTheme.space16),

          // 2. Zero Commission Policy Notice
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AngkorTheme.space12, vertical: AngkorTheme.space8),
            decoration: BoxDecoration(
              color: AngkorTheme.white,
              borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
              border: Border.all(color: AngkorTheme.border),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_outlined, size: 18, color: AngkorTheme.dark),
                const SizedBox(width: AngkorTheme.space8),
                Expanded(
                  child: Text(
                    strings.zeroCommissionGuarantee,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: AngkorTheme.dark),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AngkorTheme.space24),

          // 3. Active Delivery Progress or Available Job Feed
          if (activeJob != null) ...[
            Text(
              isKm ? 'ការងារកំពុងដំណើរការ' : 'Active Delivery Progress',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AngkorTheme.dark),
            ),
            const SizedBox(height: AngkorTheme.space12),
            _buildActiveDeliveryCard(activeJob, strings, isKm),
          ] else if (isOnline) ...[
            Text(
              strings.availableJobs,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AngkorTheme.dark),
            ),
            const SizedBox(height: AngkorTheme.space12),
            _buildIncomingJobCard(sampleIncomingJob, strings, isKm),
          ] else ...[
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Column(
                  children: [
                    const Icon(Icons.power_settings_new, size: 40, color: AngkorTheme.gray),
                    const SizedBox(height: AngkorTheme.space12),
                    Text(
                      isKm ? 'អ្នកកំពុងបិទសម្រាក។ បើកដំណើរការដើម្បីទទួលការងារដឹក' : 'You are currently offline. Switch on to receive deliveries.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AngkorTheme.gray, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
          ],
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
          items: [
            BottomNavigationBarItem(
              icon: const Icon(Icons.navigation_outlined, size: 22),
              activeIcon: const Icon(Icons.navigation, size: 22),
              label: strings.jobsNav,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.route_outlined, size: 22),
              activeIcon: const Icon(Icons.route, size: 22),
              label: strings.activeDeliveryNav,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.wallet_outlined, size: 22),
              activeIcon: const Icon(Icons.wallet, size: 22),
              label: strings.earningsNav,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.person_outline, size: 22),
              activeIcon: const Icon(Icons.person, size: 22),
              label: strings.profileNav,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIncomingJobCard(DeliveryAssignment job, DriverStrings strings, bool isKm) {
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AngkorTheme.paleGreen,
                  borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
                ),
                child: Text(
                  isKm ? 'ការងារថ្មី' : 'New Delivery Request',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: AngkorTheme.dark),
                ),
              ),
              Text(
                job.formattedFee(),
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: AngkorTheme.dark),
              ),
            ],
          ),
          const SizedBox(height: AngkorTheme.space16),

          // Route Points
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.storefront_outlined, color: AngkorTheme.dark, size: 20),
              const SizedBox(width: AngkorTheme.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strings.pickupFrom, style: const TextStyle(fontSize: 11, color: AngkorTheme.gray)),
                    Text(job.merchantName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: AngkorTheme.dark)),
                    Text(job.merchantAddress, style: const TextStyle(fontSize: 12, color: AngkorTheme.gray)),
                  ],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AngkorTheme.space12),
            child: Divider(color: AngkorTheme.border),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_on_outlined, color: AngkorTheme.dark, size: 20),
              const SizedBox(width: AngkorTheme.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strings.dropoffAt, style: const TextStyle(fontSize: 11, color: AngkorTheme.gray)),
                    Text(job.dropoffAddress, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: AngkorTheme.dark)),
                    Text('${job.customerName} (${job.distance})', style: const TextStyle(fontSize: 12, color: AngkorTheme.gray)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AngkorTheme.space16),

          // Cash to Collect Box
          Container(
            padding: const EdgeInsets.all(AngkorTheme.space12),
            decoration: BoxDecoration(
              color: AngkorTheme.lightGray,
              borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(strings.collectFromCustomer, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AngkorTheme.dark)),
                Text(job.formattedTotalCash(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AngkorTheme.dark)),
              ],
            ),
          ),
          const SizedBox(height: AngkorTheme.space16),

          // Primary Solid Dark Button (#171A18, Text White)
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () {
                ref.read(activeJobProvider.notifier).acceptJob(job);
              },
              child: Text(strings.acceptJob, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveDeliveryCard(DeliveryAssignment job, DriverStrings strings, bool isKm) {
    String stepLabel = '';
    String nextButtonLabel = '';

    switch (job.currentStep) {
      case DriverDeliveryStep.headingToMerchant:
        stepLabel = isKm ? '១. កំពុងធ្វើដំណើរទៅកាន់ហាង' : '1. Heading to Merchant';
        nextButtonLabel = strings.arrivedMerchant;
        break;
      case DriverDeliveryStep.atMerchant:
        stepLabel = isKm ? '២. មកដល់ហាង រង់ចាំទទួលទំនិញ' : '2. At Merchant, waiting for items';
        nextButtonLabel = strings.confirmPickup;
        break;
      case DriverDeliveryStep.pickedUp:
        stepLabel = isKm ? '៣. ទទួលទំនិញរួចរាល់ កំពុងដឹកទៅអតិថិជន' : '3. Picked Up, in transit to destination';
        nextButtonLabel = strings.arrivedCustomer;
        break;
      case DriverDeliveryStep.arrivedCustomer:
        stepLabel = isKm ? '៤. មកដល់ទីតាំងអតិថិជន ប្រគល់ទំនិញ & ទទួលលុយ' : '4. Arrived at Customer, collect payment';
        nextButtonLabel = strings.completeDelivery;
        break;
      case DriverDeliveryStep.delivered:
        stepLabel = isKm ? '៥. បានបញ្ចប់ការដឹកជញ្ជូន' : '5. Delivery Completed';
        nextButtonLabel = 'Done';
        break;
    }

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
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AngkorTheme.paleGreen,
              borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
            ),
            child: Text(
              stepLabel,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AngkorTheme.dark),
            ),
          ),
          const SizedBox(height: AngkorTheme.space16),

          Text(
            '${isKm ? 'ហាង:' : 'Merchant:'} ${job.merchantName}',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: AngkorTheme.dark),
          ),
          const SizedBox(height: 2),
          Text(
            '${isKm ? 'ទីតាំង:' : 'Drop-off:'} ${job.dropoffAddress}',
            style: const TextStyle(fontSize: 13, color: AngkorTheme.gray),
          ),
          const SizedBox(height: AngkorTheme.space8),

          Row(
            children: [
              const Icon(Icons.phone_outlined, size: 16, color: AngkorTheme.dark),
              const SizedBox(width: AngkorTheme.space8),
              Text(
                '${job.customerName}: ${job.customerPhone}',
                style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: AngkorTheme.dark),
              ),
            ],
          ),
          const SizedBox(height: AngkorTheme.space12),

          Container(
            padding: const EdgeInsets.all(AngkorTheme.space12),
            decoration: BoxDecoration(
              color: AngkorTheme.lightGray,
              borderRadius: BorderRadius.circular(AngkorTheme.radiusSmall),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(strings.collectFromCustomer, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AngkorTheme.dark)),
                Text(job.formattedTotalCash(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AngkorTheme.dark)),
              ],
            ),
          ),
          const SizedBox(height: AngkorTheme.space16),

          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () {
                ref.read(activeJobProvider.notifier).progressStep();
              },
              child: Text(nextButtonLabel, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
            ),
          ),
        ],
      ),
    );
  }
}
