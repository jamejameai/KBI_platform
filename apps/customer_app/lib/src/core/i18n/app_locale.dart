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

  // ANGKOR Brand
  String get brandName => isKm ? 'អង្គរ' : 'ANGKOR';
  String get tagline => isKm ? 'តភ្ជាប់កម្ពុជា' : 'Cambodia, connected.';
  String get appTitle => brandName;

  String get deliverTo => isKm ? 'ទីតាំងដឹកជញ្ជូន' : 'Deliver to';
  String get searchHint => isKm ? 'ស្វែងរកហាង ឬមុខម្ហូប' : 'Search merchants and items';

  // Categories without decorative emoji
  String get foodCategory => isKm ? 'អាហារ & គុយទាវ' : 'Food & Dining';
  String get coffeeCategory => isKm ? 'កាហ្វេ & ភេសជ្ជៈ' : 'Coffee & Beverages';
  String get martCategory => isKm ? 'ផ្សារទំនិញ' : 'Groceries';
  String get pharmacyCategory => isKm ? 'ឱសថ & សុខភាព' : 'Pharmacy';

  // Navigation
  String get homeNav => isKm ? 'ទំព័រដើម' : 'Home';
  String get exploreNav => isKm ? 'រុករក' : 'Explore';
  String get cartNav => isKm ? 'កន្ត្រក' : 'Cart';
  String get ordersNav => isKm ? 'ការកុម្ម៉ង់' : 'Orders';
  String get accountNav => isKm ? 'គណនី' : 'Account';

  // Policy & Clarity
  String get zeroCommissionPolicy => isKm ? 'គោលការណ៍កម្រៃសេវា ០%' : '0% Commission Policy';
  String get directPaymentNotice => isKm 
    ? 'ការទូទាត់ផ្ទាល់រវាងអតិថិជន ហាង និងអ្នកដឹកជញ្ជូន' 
    : 'Direct transparent payment between customer, merchant, and driver.';

  String get addToCart => isKm ? 'បន្ថែម' : 'Add';
  String get checkout => isKm ? 'ទូទាត់ប្រាក់' : 'Checkout';
  String get itemsSubtotal => isKm ? 'តម្លៃទំនិញ' : 'Subtotal';
  String get deliveryFee => isKm ? 'ថ្លៃដឹកជញ្ជូន' : 'Delivery';
  String get totalAmount => isKm ? 'សរុប' : 'Total';

  // Payment Options
  String get cashPayment => isKm ? 'ទូទាត់ជាសាច់ប្រាក់' : 'Cash Payment';
  String get cashPaymentDesc => isKm ? 'បង់ប្រាក់ផ្ទាល់ពេលទទួលទំនិញ' : 'Pay direct cash upon delivery';
  String get khqrPayment => isKm ? 'KHQR / បាគង' : 'KHQR / Bakong';
  String get khqrPaymentDesc => isKm ? 'ស្កេនទូទាត់ផ្ទាល់ជាមួយអ្នកដឹក' : 'Direct scan to driver without intermediary fee';
}
