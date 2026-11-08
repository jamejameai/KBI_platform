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

class AppStrings {
  final AppLanguage lang;
  AppStrings(this.lang);

  bool get isKm => lang == AppLanguage.km;

  String get appTitle => isKm ? 'កម្មវិធីសេវាកម្មកម្ពុជា' : 'Cambodia Super App';
  String get deliverTo => isKm ? 'ដឹកជញ្ជូនទៅកាន់' : 'Deliver to';
  String get searchHint => isKm ? 'ស្វែងរកហាង ឬមុខម្ហូប...' : 'Search food & shops...';
  String get foodCategory => isKm ? 'អាហារ & គុយទាវ' : 'Food & Noodles';
  String get coffeeCategory => isKm ? 'កាហ្វេ & ភេសជ្ជៈ' : 'Coffee & Drinks';
  String get martCategory => isKm ? 'ផ្សារទំនិញ' : 'Mart & Groceries';
  String get pharmacyCategory => isKm ? 'ឱសថស្ថាន' : 'Pharmacy';
  String get homeNav => isKm ? 'ទំព័រដើម' : 'Home';
  String get exploreNav => isKm ? 'រុករក' : 'Explore';
  String get cartNav => isKm ? 'កន្ត្រក' : 'Cart';
  String get ordersNav => isKm ? 'ការកុម្ម៉ង់' : 'Orders';
  String get accountNav => isKm ? 'គណនី' : 'Account';
  String get zeroCommissionPolicy => isKm ? 'គោលការណ៍កម្រៃសេវា ០%' : '0% Commission Policy';
  String get directPaymentNotice => isKm 
    ? 'អតិថិជនបង់ថ្លៃទំនិញផ្ទាល់ទៅហាង និងថ្លៃដឹកផ្ទាល់ទៅអ្នកដឹក' 
    : 'Customers pay merchants & drivers directly without escrow';
  String get addToCart => isKm ? 'ដាក់ចូលកន្ត្រក' : 'Add to Cart';
  String get checkout => isKm ? 'គិតលុយ' : 'Checkout';
  String get itemsSubtotal => isKm ? 'ថ្លៃទំនិញ' : 'Items Subtotal';
  String get deliveryFee => isKm ? 'ថ្លៃសេវាដឹកជញ្ជូន' : 'Delivery Fee';
  String get totalAmount => isKm ? 'ទឹកប្រាក់សរុប' : 'Total Amount';
}
