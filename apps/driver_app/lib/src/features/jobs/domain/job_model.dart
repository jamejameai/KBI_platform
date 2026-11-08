enum DriverDeliveryStep {
  headingToMerchant,
  atMerchant,
  pickedUp,
  arrivedCustomer,
  delivered,
}

class DeliveryAssignment {
  final String id;
  final String orderNumber;
  final String merchantName;
  final String merchantAddress;
  final String customerName;
  final String customerPhone;
  final String dropoffAddress;
  final String distance;
  final int deliveryFeeKhr;
  final double deliveryFeeUsd;
  final int productCostKhr;
  final double productCostUsd;
  final DriverDeliveryStep currentStep;

  const DeliveryAssignment({
    required this.id,
    required this.orderNumber,
    required this.merchantName,
    required this.merchantAddress,
    required this.customerName,
    required this.customerPhone,
    required this.dropoffAddress,
    required this.distance,
    required this.deliveryFeeKhr,
    required this.deliveryFeeUsd,
    required this.productCostKhr,
    required this.productCostUsd,
    this.currentStep = DriverDeliveryStep.headingToMerchant,
  });

  int get totalCashToCollectKhr => productCostKhr + deliveryFeeKhr;
  double get totalCashToCollectUsd => productCostUsd + deliveryFeeUsd;

  String formattedFee() => '${deliveryFeeKhr.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} ៛ (\$${deliveryFeeUsd.toStringAsFixed(2)})';
  String formattedTotalCash() => '${totalCashToCollectKhr.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} ៛ (\$${totalCashToCollectUsd.toStringAsFixed(2)})';
}

