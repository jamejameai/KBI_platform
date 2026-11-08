import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AppLanguage { km, en }

class LocaleNotifier extends Notifier<AppLanguage> {
  @override
  AppLanguage build() => AppLanguage.km;

  void setKhmer() => state = AppLanguage.km;
  void setEnglish() => state = AppLanguage.en;
  void toggle() => state = state == AppLanguage.km ? AppLanguage.en : AppLanguage.km;
}

final localeProvider = NotifierProvider<LocaleNotifier, AppLanguage>(LocaleNotifier.new);

class DriverStrings {
  final AppLanguage lang;
  DriverStrings(this.lang);

  bool get isKm => lang == AppLanguage.km;

  // ANGKOR Driver
  String get brandName => isKm ? 'អង្គរ • អ្នកដឹកជញ្ជូន' : 'ANGKOR • Driver';
  String get online => isKm ? 'បើកដំណើរការ' : 'Online';
  String get offline => isKm ? 'បិទសម្រាក' : 'Offline';
  String get todayEarnings => isKm ? 'ចំណូលថ្ងៃនេះ' : "Today's Earnings";
  String get availableJobs => isKm ? 'ការងារដឹកជញ្ជូន' : 'Available Deliveries';
  String get pickupFrom => isKm ? 'ទីតាំងយកទំនិញ' : 'Pickup';
  String get dropoffAt => isKm ? 'ទីតាំងប្រគល់ទំនិញ' : 'Drop-off';
  String get deliveryFee => isKm ? 'ថ្លៃដឹកជញ្ជូន' : 'Delivery Fee';
  String get collectFromCustomer => isKm ? 'ប្រាក់ត្រូវទទួលពីអតិថិជន' : 'Amount to Collect';
  String get acceptJob => isKm ? 'ទទួលការងារ' : 'Accept Delivery';
  String get rejectJob => isKm ? 'បដិសេធ' : 'Decline';
  String get arrivedMerchant => isKm ? 'មកដល់ហាង' : 'Arrived at Merchant';
  String get confirmPickup => isKm ? 'បញ្ជាក់ការទទួលទំនិញ' : 'Confirm Order Pickup';
  String get arrivedCustomer => isKm ? 'មកដល់ទីតាំងអតិថិជន' : 'Arrived at Destination';
  String get completeDelivery => isKm ? 'បញ្ជាក់ការប្រគល់ជោគជ័យ' : 'Confirm Delivery Completed';

  String get jobsNav => isKm ? 'ការងារ' : 'Jobs';
  String get activeDeliveryNav => isKm ? 'ដំណើរការ' : 'Active';
  String get earningsNav => isKm ? 'ចំណូល' : 'Earnings';
  String get profileNav => isKm ? 'គណនី' : 'Account';

  String get zeroCommissionGuarantee => isKm 
    ? 'កម្រៃសេវា ០% — អ្នកដឹកជញ្ជូនទទួលបានប្រាក់ ១០០%' 
    : '0% Platform Commission — You keep 100% of the delivery fee.';
}
