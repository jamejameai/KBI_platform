import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/i18n/app_locale.dart';
import '../../../core/theme/app_theme.dart';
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
    distance: '2.4 គ.ម (15 នាទី)',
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
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('បង សុខា (#DRV-102)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            Text(
              isOnline ? strings.online : strings.offline,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isOnline ? DriverAppTheme.onlineGreen : DriverAppTheme.secondarySlate,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Text(isKm ? 'EN' : 'ខ្មែរ', style: const TextStyle(fontWeight: FontWeight.bold, color: DriverAppTheme.primaryTeal)),
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
          ),
          Switch(
            value: isOnline,
            activeTrackColor: DriverAppTheme.onlineGreen,
            onChanged: (val) => setState(() => isOnline = val),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Earnings summary banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: DriverAppTheme.surfaceWhite,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: DriverAppTheme.borderGray),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strings.todayEarnings, style: const TextStyle(fontSize: 12, color: DriverAppTheme.secondarySlate)),
                    const SizedBox(height: 4),
                    const Text(
                      '45,000 ៛ (\$11.25)',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: DriverAppTheme.onlineGreen),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD1FAE5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    isKm ? '៩ ជើងដឹកជោគជ័យ' : '9 Trips Done',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: DriverAppTheme.onlineGreen),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Zero Commission banner
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Row(
              children: [
                const Icon(Icons.shield_outlined, color: Color(0xFF1D4ED8), size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    strings.zeroCommissionGuarantee,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E40AF)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Active Job in progress or Available Job Feed
          if (activeJob != null) ...[
            Text(
              isKm ? 'ការងារកំពុងដំណើរការ' : 'Active Delivery Progress',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            _buildActiveDeliveryCard(activeJob, strings, isKm),
          ] else if (isOnline) ...[
            Text(
              strings.availableJobs,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            _buildIncomingJobCard(sampleIncomingJob, strings, isKm),
          ] else ...[
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Column(
                  children: [
                    const Icon(Icons.nightlight_round, size: 48, color: DriverAppTheme.secondarySlate),
                    const SizedBox(height: 12),
                    Text(
                      isKm ? 'អ្នកកំពុងបិទសម្រាក។ បើកដំណើរការដើម្បីទទួលការងារដឹក' : 'You are currently offline. Go online to receive jobs.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: DriverAppTheme.secondarySlate, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0,
        selectedItemColor: DriverAppTheme.primaryTeal,
        unselectedItemColor: DriverAppTheme.secondarySlate,
        type: BottomNavigationBarType.fixed,
        items: [
          BottomNavigationBarItem(icon: const Icon(Icons.local_shipping), label: strings.jobsNav),
          BottomNavigationBarItem(icon: const Icon(Icons.navigation), label: strings.activeDeliveryNav),
          BottomNavigationBarItem(icon: const Icon(Icons.account_balance_wallet), label: strings.earningsNav),
          BottomNavigationBarItem(icon: const Icon(Icons.person), label: strings.profileNav),
        ],
      ),
    );
  }

  Widget _buildIncomingJobCard(DeliveryAssignment job, DriverStrings strings, bool isKm) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFCCFBF1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isKm ? 'ការងារដឹកជញ្ជូនថ្មី' : 'New Delivery Request',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: DriverAppTheme.primaryTeal),
                  ),
                ),
                Text(
                  job.formattedFee(),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: DriverAppTheme.onlineGreen),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Route points
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.store, color: DriverAppTheme.primaryTeal, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(strings.pickupFrom, style: const TextStyle(fontSize: 11, color: DriverAppTheme.secondarySlate)),
                      Text(job.merchantName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      Text(job.merchantAddress, style: const TextStyle(fontSize: 12, color: DriverAppTheme.secondarySlate)),
                    ],
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Divider(),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on, color: Color(0xFFDC2626), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(strings.dropoffAt, style: const TextStyle(fontSize: 11, color: DriverAppTheme.secondarySlate)),
                      Text(job.dropoffAddress, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      Text('${job.customerName} (${job.distance})', style: const TextStyle(fontSize: 12, color: DriverAppTheme.secondarySlate)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Cash to collect
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(strings.collectFromCustomer, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF92400E))),
                  Text(job.formattedTotalCash(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF92400E))),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Big Accept Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: () {
                  ref.read(activeJobProvider.notifier).acceptJob(job);
                },
                icon: const Icon(Icons.check_circle_outline, size: 22),
                label: Text(strings.acceptJob, style: const TextStyle(fontSize: 16)),
              ),
            ),
          ],
        ),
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
        stepLabel = isKm ? '២. បានមកដល់ហាងហើយ រង់ចាំទទួលម្ហូប' : '2. At Merchant, waiting for items';
        nextButtonLabel = strings.confirmPickup;
        break;
      case DriverDeliveryStep.pickedUp:
        stepLabel = isKm ? '៣. បានទទួលទំនិញរួចរាល់ កំពុងដឹកទៅអតិថិជន' : '3. Picked Up, in transit to drop-off';
        nextButtonLabel = strings.arrivedCustomer;
        break;
      case DriverDeliveryStep.arrivedCustomer:
        stepLabel = isKm ? '៤. បានមកដល់ទីតាំងអតិថិជន ប្រគល់ទំនិញ & ទទួលលុយ' : '4. Arrived at Customer, collect payment';
        nextButtonLabel = strings.completeDelivery;
        break;
      case DriverDeliveryStep.delivered:
        stepLabel = isKm ? '៥. បានបញ្ចប់ការដឹកជញ្ជូន' : '5. Delivery Completed';
        nextButtonLabel = 'Done';
        break;
    }

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: DriverAppTheme.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                stepLabel,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: DriverAppTheme.primaryTeal),
              ),
            ),
            const SizedBox(height: 14),

            Text(
              '${isKm ? 'ហាង:' : 'Merchant:'} ${job.merchantName}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            Text('${isKm ? 'ទីតាំង:' : 'Drop-off:'} ${job.dropoffAddress}', style: const TextStyle(fontSize: 13, color: DriverAppTheme.secondarySlate)),
            const SizedBox(height: 8),

            Row(
              children: [
                const Icon(Icons.phone, size: 18, color: DriverAppTheme.primaryTeal),
                const SizedBox(width: 6),
                Text('${job.customerName}: ${job.customerPhone}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ],
            ),
            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(strings.collectFromCustomer, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF92400E))),
                  Text(job.formattedTotalCash(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF92400E))),
                ],
              ),
            ),
            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: () {
                  ref.read(activeJobProvider.notifier).progressStep();
                },
                child: Text(nextButtonLabel, style: const TextStyle(fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
