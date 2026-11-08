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

  String get appTitle => isKm ? 'កម្មវិធីអ្នកដឹកជញ្ជូន' : 'Cambodia Super App — Driver';
  String get online => isKm ? 'បើកដំណើរការ (Online)' : 'Online (Ready)';
  String get offline => isKm ? 'បិទសម្រាក (Offline)' : 'Offline';
  String get todayEarnings => isKm ? 'ចំណូលថ្ងៃនេះ' : "Today's Earnings";
  String get availableJobs => isKm ? 'ការងារដឹកជញ្ជូនថ្មី' : 'Available Delivery Jobs';
  String get pickupFrom => isKm ? 'ទីតាំងយកទំនិញ (Pickup)' : 'Pickup Location';
  String get dropoffAt => isKm ? 'ទីតាំងប្រគល់ទំនិញ (Drop-off)' : 'Drop-off Destination';
  String get deliveryFee => isKm ? 'ថ្លៃសេវាដឹកជញ្ជូន' : 'Delivery Fee';
  String get collectFromCustomer => isKm ? 'ប្រាក់ទទួលផ្ទាល់ពីអតិថិជន' : 'Collect Cash from Customer';
  String get acceptJob => isKm ? 'ទទួលយកការងារនេះ' : 'Accept Delivery Job';
  String get rejectJob => isKm ? 'រំលង' : 'Decline';
  String get arrivedMerchant => isKm ? 'បានមកដល់ហាងហើយ' : 'Arrived at Merchant';
  String get confirmPickup => isKm ? 'បានទទួលទំនិញរួចរាល់' : 'Confirm Order Pickup';
  String get arrivedCustomer => isKm ? 'បានមកដល់ទីតាំងអតិថិជន' : 'Arrived at Destination';
  String get completeDelivery => isKm ? 'បានប្រគល់ទំនិញជោគជ័យ' : 'Confirm Delivery Complete';
  String get jobsNav => isKm ? 'ការងារ' : 'Jobs';
  String get activeDeliveryNav => isKm ? 'ដំណើរការ' : 'Active';
  String get earningsNav => isKm ? 'ចំណូល' : 'Earnings';
  String get profileNav => isKm ? 'ប្រវត្តិរូប' : 'Profile';
  String get zeroCommissionGuarantee => isKm 
    ? 'កម្រៃសេវា ០% — អ្នកដឹកជញ្ជូនទទួលបានប្រាក់ ១០០% ពេញ!' 
    : '0% Platform Commission — You keep 100% of the delivery fee!';
}

