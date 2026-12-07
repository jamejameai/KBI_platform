import '../../data/models.dart';
import '../../logic/insights.dart';
import '../money.dart';

/// All user-facing text, Khmer first then English. Keep it short and plain:
/// the app is for busy shop owners, not accountants.
class S {
  const S(this.km);
  final bool km;

  String _t(String khmer, String english) => km ? khmer : english;

  // Brand
  static const appName = 'KBI';
  static const brand = 'KBI';
  static const platformName = 'KBI Platform';
  static const fullAppName = 'Kampuchea Business Intelligence';
  static const tagline = 'KHMER BUSINESS INTELLIGENCE';

  // Navigation
  String get navHome => _t('ទំព័រដើម', 'Home');
  String get navAnalytics => _t('វិភាគ', 'Analytics');
  String get navRecords => _t('កំណត់ត្រា', 'Records');
  String get navAssistant => _t('ជំនួយការ AI', 'Assistant');
  String get navStock => _t('ស្តុក', 'Stock');
  String get navDebts => _t('បំណុល', 'Debts');
  String get navAi => _t('ជំនួយការ AI', 'AI');
  String get navOptions => _t('ជម្រើស', 'Options');

  // Data Analytics dashboard
  String get analyticsTitle => _t('ការវិភាគទិន្នន័យ', 'Data Analytics');
  String get overview => _t('ទិដ្ឋភាពទូទៅ', 'Overview');
  String get performance => _t('ប្រសិទ្ធភាពអាជីវកម្ម', 'Business performance');
  String get range7d => _t('៧ថ្ងៃ', '7D');
  String get range1m => _t('១ខែ', '1M');
  String get range3m => _t('៣ខែ', '3M');
  String get range1y => _t('១ឆ្នាំ', '1Y');
  String get rangeAll => _t('ទាំងអស់', 'ALL');
  String get profitMargin => _t('អត្រាចំណេញ', 'Profit margin');
  String get expenseRatio => _t('សមាមាត្រចំណាយ', 'Expense ratio');
  String get cashflowHealth => _t('សុខភាពលំហូរសាច់ប្រាក់', 'Cashflow health');
  String get netCashflow => _t('លំហូរសាច់ប្រាក់សុទ្ធ', 'Net cashflow');
  String get avgSale => _t('មធ្យមក្នុង១លើក', 'Avg sale');
  String get stockValue => _t('តម្លៃស្តុកសរុប', 'Stock value');
  String get potentialProfit => _t('ចំណេញរំពឹងទុក', 'Est. profit');
  String get receivables => _t('ប្រាក់ជំពាក់សរុប', 'Receivables');
  String get totalRecords => _t('កំណត់ត្រាសរុប', 'Total records');
  String get breakdown => _t('ការបែងចែក', 'Breakdown');
  String get salesDistribution => _t('ការបែងចែកការលក់', 'Sales distribution');
  String get expenseDistribution =>
      _t('ការបែងចែកចំណាយ', 'Expense distribution');
  String get directSales => _t('លក់ផ្ទាល់ / លក់រាយ', 'Direct cash sales');
  String get otherCategory => _t('ផ្សេងៗ', 'Other');
  String get topSellers => _t('ទំនិញលក់ដាច់បំផុត', 'Top sellers');
  String get needsAttention => _t('ត្រូវយកចិត្តទុកដាក់', 'Needs attention');
  String get allClear => _t('អ្វីៗដំណើរការល្អ!', 'Everything looks healthy!');
  String get allClearBody => _t(
      'គ្មានទំនិញជិតអស់ស្តុក ឬបំណុលកកស្ទះទេ។',
      'No low-stock items or unpaid customer balances right now.');
  String get vsLastPeriod => _t('ធៀបនឹងរយៈពេលមុន', 'vs prior period');
  String get quickActions => _t('ចូលរហ័ស', 'Quick access');
  String get watchlists => _t('តាមដានសំខាន់ៗ', 'Business health');
  String get quickAmounts => _t('ចំនួនរហ័ស', 'Quick amounts');
  String get tapChartHint =>
      _t('អូសលើក្រាហ្វដើម្បីមើលលម្អិត', 'Drag chart to inspect values');
  String recordsCount(int n) =>
      _t('$n កំណត់ត្រា', '$n ${n == 1 ? 'record' : 'records'}');
  String debtorsCount(int n) =>
      _t('$n អតិថិជន', '$n ${n == 1 ? 'customer' : 'customers'}');
  String unitsSold(int n, String unit) =>
      _t('លក់បាន $n $unit', '$n $unit sold');
  String get activeOrders => _t('ការកុម្ម៉ង់កំពុងបើក', 'Open menu orders');

  // Options launcher
  String get allFeatures => _t('មុខងារទាំងអស់', 'All features');
  String get dailyWork => _t('ការងារប្រចាំថ្ងៃ', 'Daily work');
  String get shopAndSettings => _t('ហាង និងការកំណត់', 'Shop & settings');
  String get settingsTitle => _t('ការកំណត់', 'Settings');
  String get close => _t('បិទ', 'Close');
  String get view => _t('មើល', 'View');

  // Notifications
  String get notifications => _t('ការជូនដំណឹង', 'Notifications');
  String get noNotifications =>
      _t('មិនទាន់មានការជូនដំណឹងទេ', 'No notifications yet');
  String get noNotificationsBody => _t(
      'ពេលអតិថិជនកុម្ម៉ង់តាម Telegram Mini App ឬកូដ QR វានឹងបង្ហាញនៅទីនេះ។',
      'When a customer orders from your Telegram Mini App or QR menu, it shows up here.');
  String get orderSound => _t('សំឡេងការកុម្ម៉ង់ថ្មី', 'Sound for new orders');
  String get orderSoundHelp => _t(
      'រោទ៍ពេលអតិថិជនកុម្ម៉ង់ ទោះបីទូរសព្ទដាក់ស្ងាត់ក៏ដោយ។',
      'Rings when a customer orders, even on silent mode.');
  String get testSound => _t('សាកល្បង', 'Test');
  String get newSection => _t('មិនទាន់មើល', 'Unread');
  String get earlierSection => _t('មុននេះ', 'Earlier');
  String unreadNotifications(int n) =>
      _t('ការជូនដំណឹងថ្មី $n', '$n new notification${n == 1 ? '' : 's'}');
  String get kbiLiveOrders =>
      _t('ការជូនដំណឹង Telegram និងអនឡាញ', 'KBI Live Order Alerts');
  String get kbiLiveOrdersHint => _t(
      'ភ្ជាប់គណនី KBI ដើម្បីទទួលសំឡេងរោទ៍ពេលមានការកុម្ម៉ង់ថ្មីពី Telegram Mini App។',
      'Connect your KBI account to hear instant alerts from Telegram Mini App & QR orders.');
  String get connectKbiServer => _t('ភ្ជាប់គណនី KBI', 'Connect KBI');
  String get kbiServerUrl => _t('តំណម៉ាស៊ីនមេ KBI (HTTPS)', 'KBI Server URL');
  String get kbiPassword => _t('ពាក្យសម្ងាត់', 'Password');
  String get kbiDisconnect => _t('ផ្តាច់', 'Disconnect');
  String get kbiLiveActive => _t('កំពុងភ្ជាប់ផ្ទាល់', 'Live alerts active');
  String get acceptNow => _t('ទទួលភ្លាម', 'Accept');
  String get shopInfoShort => _t('ព័ត៌មានហាង', 'Shop info');
  String get aiSettingsShort => _t('ការកំណត់ AI', 'AI settings');

  // Common
  String get save => _t('រក្សាទុក', 'Save');
  String get cancel => _t('បោះបង់', 'Cancel');
  String get delete => _t('លុប', 'Delete');
  String get edit => _t('កែប្រែ', 'Edit');
  String get add => _t('បន្ថែម', 'Add');
  String get call => _t('ហៅទូរសព្ទ', 'Call');
  String get undo => _t('មិនធ្វើវិញ', 'Undo');
  String get sale => _t('លក់', 'Sale');
  String get expense => _t('ចំណាយ', 'Expense');
  String get sales => _t('ការលក់', 'Sales');
  String get expenses => _t('ចំណាយ', 'Expenses');
  String get profit => _t('ចំណេញ', 'Profit');
  String get loss => _t('ខាត', 'Loss');
  String get today => _t('ថ្ងៃនេះ', 'Today');
  String get yesterday => _t('ម្សិលមិញ', 'Yesterday');
  String get thisMonth => _t('ខែនេះ', 'This month');
  String get note => _t('កំណត់សម្គាល់', 'Note');
  String get optional => _t('មិនចាំបាច់', 'optional');
  String get phone => _t('លេខទូរសព្ទ', 'Phone');
  String get amount => _t('ចំនួនទឹកប្រាក់', 'Amount');
  String get required => _t('សូមបំពេញ', 'Required');
  String get invalidAmount =>
      _t('ចំនួនទឹកប្រាក់មិនត្រឹមត្រូវ', 'Enter a valid amount');
  String get invalidNumber => _t('លេខមិនត្រឹមត្រូវ', 'Enter a valid number');
  String get saved => _t('បានរក្សាទុក', 'Saved');
  String get deleted => _t('បានលុប', 'Deleted');
  String get seeAll => _t('មើលទាំងអស់', 'See all');
  String get confirmDelete => _t('លុបមែនទេ?', 'Delete this?');
  String get cannotUndo =>
      _t('សកម្មភាពនេះមិនអាចត្រឡប់វិញបានទេ។', 'This cannot be undone.');

  String get chooseLanguage => _t('ជ្រើសរើសភាសា', 'Choose language');

  // Log in & sign up (same wording as the website)
  String get authWelcomeBack => _t('សូមស្វាគមន៍', 'Welcome back');
  String get authLogIn => _t('ចូល', 'Log in');
  String get authLogOut => _t('ចាកចេញ', 'Log out');
  String get authLogOutBody => _t(
      'ទិន្នន័យហាងនៅលើទូរសព្ទនេះដដែល។ ការកុម្ម៉ង់ថ្មីនឹងឈប់មកដល់ទូរសព្ទនេះ។',
      'Your shop data stays on this phone. New online orders will stop arriving here.');
  String get authAccount => _t('គណនី KBI', 'KBI account');
  String get authForgot => _t('ភ្លេចពាក្យសម្ងាត់?', 'Forgot password?');
  String get authNewBusiness =>
      _t('បង្កើតអាជីវកម្មរបស់អ្នក', 'Create your business');
  String get authHaveAccount =>
      _t('មានគណនីរួចហើយ? ចូល', 'Already have an account? Log in');
  String get authChooseType =>
      _t('សូមជ្រើសរើសប្រភេទអាជីវកម្ម', 'Choose your business type');
  String get authAboutYou => _t('អំពីអ្នក', 'About you');
  String get authYourName => _t('ឈ្មោះរបស់អ្នក', 'Your name');
  String get authCreateAccount =>
      _t('បង្កើតគណនីរបស់អ្នក', 'Create your account');
  String get authCreateBusiness => _t('បង្កើតអាជីវកម្ម', 'Create business');
  String get authSkip =>
      _t('ប្រើលើទូរសព្ទនេះសិន', 'Use on this phone for now');
  String get authEmail => _t('អ៊ីមែល', 'Email');
  String get authPasswordHint => _t(
      'យ៉ាងតិច ១០ តួអក្សរ មានទាំងអក្សរ និងលេខ។',
      'At least 10 characters with letters and numbers.');
  String get authShowPassword => _t('បង្ហាញពាក្យសម្ងាត់', 'Show password');
  String get authHidePassword => _t('លាក់ពាក្យសម្ងាត់', 'Hide password');
  String get authBack => _t('ថយក្រោយ', 'Back');
  String authStep(int n, int total) =>
      _t('ជំហានទី $n នៃ $total', 'Step $n of $total');
  String get authWrong => _t('អ៊ីមែល ឬពាក្យសម្ងាត់មិនត្រឹមត្រូវ។',
      'Wrong email or password.');
  String get authEmailTaken => _t('អ៊ីមែលនេះមានគណនីរួចហើយ។ សូមចូល។',
      'This email already has an account. Log in instead.');
  String get authEmailInvalid =>
      _t('អ៊ីមែលមិនត្រឹមត្រូវ។', 'Enter a valid email.');
  String get authPasswordWeak => _t('សូមជ្រើសរើសពាក្យសម្ងាត់ដែលពិបាកទាយជាងនេះ។',
      'Choose a stronger password.');
  String get authNoBusiness => _t('គណនីនេះមិនទាន់មានអាជីវកម្មទេ។',
      'This account has no business yet.');
  String get authTooMany => _t('ព្យាយាមច្រើនដងពេក។ សូមរង់ចាំបន្តិច។',
      'Too many tries. Please wait a little.');
  String get authOffline => _t('មិនអាចភ្ជាប់ទៅ KBI បានទេ។ សូមពិនិត្យអ៊ីនធឺណិត។',
      "Can't reach KBI. Check your internet.");
  String get authFailed => _t('មានបញ្ហា។ សូមព្យាយាមម្តងទៀត។',
      'Something went wrong. Please try again.');
  String get businessName => _t('ឈ្មោះអាជីវកម្ម', 'Business name');
  String get businessNameHint =>
      _t('ឧ. ហាងលក់ចាប់ហួយ សុខា', 'e.g. Sokha Grocery');
  String get trySample =>
      _t('សាកល្បងជាមួយទិន្នន័យគំរូ', 'Try with sample data');
  String get dataStaysOnPhone => _t(
      'ទិន្នន័យរបស់អ្នករក្សាទុកនៅលើទូរសព្ទនេះ។',
      'Your data is saved on this phone.');
  String welcomeOwner(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return _t('សូមស្វាគមន៍', 'Welcome');
    return _t('សូមស្វាគមន៍, $clean', 'Welcome, $clean');
  }

  String ownerShopTitle(String shopName) => welcomeOwner(shopName);
  String get shopBrandLogo => _t('រូបសញ្ញាហាង', 'Shop brand logo');
  String get shopBanner => _t('ផ្ទាំងបដាហាង', 'Shop banner');
  String get addLogo => _t('ដាក់រូបហាង', 'Add logo');
  String get changeLogo => _t('ប្តូររូបហាង', 'Change logo');
  String get addBanner => _t('ដាក់ផ្ទាំងបដា', 'Add banner');
  String get changeBanner => _t('ប្តូរផ្ទាំងបដា', 'Change banner');
  String get shopBrandOptional =>
      _t('រូបសញ្ញា និងផ្ទាំងបដាហាង (មិនចាំបាច់)', 'Shop brand logo & banner (optional)');
  String get editShop => _t('កែព័ត៌មានហាង', 'Edit shop');

  // Home
  String greeting(DateTime now) {
    final h = now.hour;
    if (h < 12) return _t('អរុណសួស្តី', 'Good morning');
    if (h < 17) return _t('ទិវាសួស្តី', 'Good afternoon');
    return _t('សាយណ្ហសួស្តី', 'Good evening');
  }

  String get todayProfit => _t('ចំណេញថ្ងៃនេះ', "Today's profit");
  String get todayLoss => _t('ខាតថ្ងៃនេះ', "Today's loss");
  String get last7Days => _t('៧ ថ្ងៃចុងក្រោយ', 'Last 7 days');
  String get aiTips => _t('ការណែនាំពី AI', 'AI recommendations');
  String get recentRecords => _t('កំណត់ត្រាថ្មីៗ', 'Recent records');
  String lowStockCount(int n) => _t('ទំនិញ $n មុខជិតអស់ស្តុក',
      '$n product${n == 1 ? '' : 's'} low on stock');
  String owedTotal(String amount) =>
      _t('អតិថិជនជំពាក់ $amount', 'Customers owe you $amount');
  String get emptyHomeTitle =>
      _t('ចាប់ផ្តើមកត់ត្រាថ្ងៃនេះ', "Record today's business");
  String get emptyHomeBody => _t(
      'ចុចប៊ូតុង «កត់ត្រា» ហើយនិយាយ៖ «ថ្ងៃនេះលក់បាន 250 ដុល្លារ ចំណាយ 80 ដុល្លារ»',
      'Tap “Record” and say: “Today I sold \$250 and spent \$80”');
  String get record => _t('កត់ត្រា', 'Record');
  String get more => _t('បន្ថែមទៀត', 'More');

  // Record sheet
  String get newRecord => _t('កត់ត្រាថ្មី', 'New record');
  String get receipt => _t('បង្កាន់ដៃ', 'Receipt');
  String get takePhoto => _t('ថតបង្កាន់ដៃ', 'Photo receipt');
  String get fromGallery => _t('ពីរូបភាព', 'From gallery');
  String get removePhoto => _t('ដករូបចេញ', 'Remove photo');
  String get receiptHelp => _t(
      'ថតបង្កាន់ដៃទុកជាភស្តុតាង ហើយបញ្ចូលចំនួនទឹកប្រាក់ខាងលើ។',
      'Keep a photo of the receipt as proof and enter the amount above.');
  String get photoFailed =>
      _t('មិនអាចយករូបភាពបានទេ', 'Could not get the photo');
  String get date => _t('កាលបរិច្ឆេទ', 'Date');
  String recordedN(int n) =>
      _t('បានកត់ត្រា $n', 'Recorded $n item${n == 1 ? '' : 's'}');
  String get collectMoney => _t('ប្រមូលប្រាក់', 'Collect money');
  String collectMoneyAmount(String amount) =>
      _t('ប្រមូលប្រាក់ · $amount', 'Collect money · $amount');
  String get selectSoldItems =>
      _t('ជ្រើសរើសទំនិញដែលបានលក់', 'Select sold items');
  String get searchProducts => _t('ស្វែងរកទំនិញ…', 'Search products…');
  String get noMatchingProducts =>
      _t('រកមិនឃើញទំនិញទេ', 'No matching products');
  String get needStockFirstTitle =>
      _t('សូមបន្ថែមទំនិញក្នុងស្តុកជាមុន', 'Add products to Stock first');
  String get needStockFirstBody => _t(
      'បន្ថែមទំនិញក្នុងស្តុកម្តង ដើម្បីចុចជ្រើស ចំនួន និងគណនាតម្លៃលក់ដោយស្វ័យប្រវត្តិ។',
      'Add your products in Stock once so you can tap items, set quantities, and auto-calculate prices.');
  String get manualAmount => _t('បញ្ចូលទឹកប្រាក់ដោយដៃ', 'Manual amount');
  String get pickFromStock => _t('ជ្រើសពីស្តុក', 'Pick from stock');
  String get outOfStock => _t('អស់ស្តុក', 'Out of stock');
  String get newItem => _t('ទំនិញថ្មី', 'New item');
  String selectedItemsCount(int n) =>
      _t('បានជ្រើស $n មុខ', '$n item${n == 1 ? '' : 's'} selected');
  String get soldItems => _t('ទំនិញបានលក់', 'Sold items');
  String stockLeft(int n, String unit) => _t('នៅសល់ $n $unit', '$n $unit left');

  // Records
  String get all => _t('ទាំងអស់', 'All');
  String get noRecords => _t('មិនទាន់មានកំណត់ត្រាក្នុងខែនេះទេ',
      'No records for this month yet');
  String get recordDetails => _t('ព័ត៌មានលម្អិត', 'Record details');
  String get enteredAs => _t('បានបញ្ចូលជា', 'Entered as');
  String get deleteRecord => _t('លុបកំណត់ត្រា', 'Delete record');
  String get stockRestoredNote => _t(
      'បើជាការលក់ ឬទិញទំនិញពីស្តុក ចំនួនស្តុកនឹងត្រូវកែវិញដោយស្វ័យប្រវត្តិ។',
      'If this was a stock sale or restock, the stock count is corrected automatically.');
  String get previousMonth => _t('ខែមុន', 'Previous month');
  String get nextMonth => _t('ខែបន្ទាប់', 'Next month');

  // Assistant
  String get angkorIntelligence => 'Angkor Intelligence';
  String get assistantTitle => _t('ជំនួយការ AI', 'AI Assistant');
  String get assistantHello => _t(
      'សួស្តីបង! ខ្ញុំគឺ Angkor Intelligence ជំនួយការផ្ទាល់ខ្លួនរបស់ហាងបង។ ថ្ងៃនេះបងចង់និយាយលេង ឬឱ្យខ្ញុំជួយមើលការលក់ ចំណេញ តម្លៃ ស្តុក កំណត់ចំណាំ និងបំណុលអតិថិជន ក៏សួរបានភ្លាមណាបង!',
      "Hi Bong! I'm Angkor Intelligence, your shop's business partner. Ask me anything anytime — general chat, sales, profit, prices, stock, notes, or customer debts!");
  String assistantGreeting({String shopName = '', String ownerName = ''}) {
    final rawOwner = ownerName.trim();
    if (rawOwner.isEmpty && shopName.trim().isEmpty) return assistantHello;
    final hasBongPrefix = RegExp(r'^(បង|bong)\b', caseSensitive: false)
        .hasMatch(rawOwner);
    final kmWho = rawOwner.isEmpty
        ? 'បង'
        : (hasBongPrefix ? rawOwner : 'បង$rawOwner');
    final enWho = rawOwner.isEmpty
        ? 'Bong'
        : (hasBongPrefix ? rawOwner : 'Bong $rawOwner');
    return _t(
      'សួស្តី $kmWho! ថ្ងៃនេះលក់ដូរម៉េចដែរ? បងចង់ជជែកលេង ឬឱ្យខ្ញុំជួយវិភាគការលក់ តម្លៃ ស្តុក កំណត់ចំណាំ និងបញ្ហាហាងផ្សេងៗ ក៏ប្រាប់បានណាបង!',
      "Hi $enWho! How is business going today? We can chat naturally or check your sales, prices, stock, notes, and any shop problem right away!",
    );
  }

  String get aiSubtitle => _t(
      'ជំនួយការអាជីវកម្មកម្ពុជា', 'Kampuchea Business Intelligence');
  String get statusActive => _t('កំពុងសកម្ម', 'Active now');
  String get statusTyping => _t('កំពុងវាយ…', 'Typing…');
  String get statusOffline => _t('គ្មានអ៊ីនធឺណិត', 'Offline mode');
  String get msgSent => _t('បានផ្ញើ', 'Sent');
  String get msgSeen => _t('បានមើល', 'Seen');
  String get backToHome => _t('ទំព័រដើម', 'Back to Home');
  String get newChat => _t('សន្ទនាថ្មី', 'New chat');
  String get retry => _t('ព្យាយាមម្តងទៀត', 'Retry');
  String get offlineReplyBadge =>
      _t('ឆ្លើយដោយប្រព័ន្ធក្នុងទូរសព្ទ', 'Offline local reply');
  String get aiKeyMissingHint => _t(
      'មិនទាន់កំណត់ Groq API key — កំពុងប្រើប្រព័ន្ធគ្មានអ៊ីនធឺណិត',
      'Groq API key not set — using offline assistant');
  String get askHint => _t('សរសេរសារ ឬសួរសំណួរ…', 'Message Angkor Intelligence…');
  String get send => _t('ផ្ញើ', 'Send');
  List<String> get suggestedQuestions => km
      ? const [
          'ខែនេះខ្ញុំចំណេញប៉ុន្មាន?',
          'វិភាគស្តុក តម្លៃ និងកំណត់សម្គាល់',
          'ថ្ងៃនេះលក់បានប៉ុន្មាន?',
          'ទំនិញអ្វីលក់ដាច់ជាងគេ?',
          'អ្នកណាជំពាក់ខ្ញុំ?',
          'តើនរណាជាអ្នកបង្កើតកម្មវិធីនេះ?',
          'ណែនាំខ្ញុំបន្តិច',
        ]
      : const [
          'How much profit this month?',
          'Analyze my stock, prices & notes',
          'How much did I sell today?',
          'What sells best?',
          'Who owes me money?',
          'Who developed this app?',
          'Give me advice',
        ];
  String get saveTheseRecords =>
      _t('រក្សាទុកកំណត់ត្រាទាំងនេះ', 'Save these records');
  String get assistantNote => _t(
      'ចម្លើយគណនាពីកំណត់ត្រាលើទូរសព្ទរបស់អ្នក។',
      'Answers are calculated from the records on your phone.');

  // Stock
  String get stockTitle => _t('ស្តុកទំនិញ', 'Stock');
  String get addProduct => _t('បន្ថែមទំនិញ', 'Add product');
  String get editProduct => _t('កែទំនិញ', 'Edit product');
  String get productName => _t('ឈ្មោះទំនិញ', 'Product name');
  String get unit => _t('ឯកតា', 'Unit');
  String get unitHint => _t('ឧ. ដប កញ្ចប់ គីឡូ', 'e.g. bottle, pack, kg');
  String get inStock => _t('ក្នុងស្តុក', 'In stock');
  String get lowStockAt => _t('ជូនដំណឹងពេលនៅសល់', 'Alert when stock is at');
  String get salePrice => _t('តម្លៃលក់ (\$)', 'Selling price (\$)');
  String get costPrice => _t('តម្លៃដើម (\$)', 'Cost price (\$)');
  String get supplier => _t('អ្នកផ្គត់ផ្គង់', 'Supplier');
  String get none => _t('គ្មាន', 'None');
  String get low => _t('ជិតអស់', 'Low');
  String get sell => _t('លក់', 'Sell');
  String get restock => _t('បន្ថែមស្តុក', 'Restock');
  String get quantity => _t('ចំនួន', 'Quantity');
  String get total => _t('សរុប', 'Total');
  String get totalCost => _t('ថ្លៃទិញសរុប (\$)', 'Total cost (\$)');
  String get totalCostHelp => _t('បើបញ្ចូល ថ្លៃនេះនឹងកត់ត្រាជាចំណាយ។',
      'If filled in, this is recorded as an expense.');
  String get notEnoughStock => _t('ស្តុកមិនគ្រប់គ្រាន់', 'Not enough stock');
  String get noProducts => _t('មិនទាន់មានទំនិញទេ', 'No products yet');
  String get noProductsBody => _t(
      'បន្ថែមទំនិញដើម្បីតាមដានស្តុក និងដឹងថាទំនិញអ្វីលក់ដាច់។',
      'Add products to track stock and see what sells best.');
  String productsCount(int n) =>
      _t('ទំនិញ $n មុខ', '$n product${n == 1 ? '' : 's'}');
  String soldItem(String name, int q) =>
      _t('បានលក់ $name × $q', 'Sold $name × $q');
  String restockedItem(String name, int q) =>
      _t('បានបន្ថែម $name +$q', 'Restocked $name +$q');
  String get profitPerUnit => _t('ចំណេញក្នុងមួយឯកតា', 'Profit per unit');
  String get deleteProduct => _t('លុបទំនិញ', 'Delete product');
  String get productPhoto => _t('រូបភាពទំនិញ', 'Product photo');
  String get productPhotoHint => _t(
      'បន្ថែមរូបភាពសម្រាប់ស្តុក និងការលក់រហ័ស',
      'Optional · shown in Stock and quick sales');
  String get takeProductPhoto => _t('កាមេរ៉ា', 'Camera');
  String get chooseFromGallery => _t('រូបភាព', 'Gallery');
  String get changePhoto => _t('ប្តូររូបភាព', 'Change photo');
  String get aiStudioTitle => _t('ជំនួយការ AI សម្អាតរូបភាព', 'AI Photo Assistant');
  String get aiStandbyReady => _t(
      'AI រង់ចាំជាស្រេច · សម្អាតផ្ទៃខាងក្រោយទៅជាពណ៌សស្អាត',
      'AI standing by · Cleans background to crisp white');
  String get aiCleaning =>
      _t('AI កំពុងសម្អាតរូបភាព…', 'AI is cleaning the photo…');
  String get aiCleanNow => _t('សម្អាតផ្ទៃសដោយ AI', 'Clean with AI');
  String get aiCleanedBadge =>
      _t('បានសម្អាតដោយ AI · ផ្ទៃពណ៌ស', 'Cleaned with AI · White background');
  String get aiRevertOriginal => _t('ប្រើរូបដើមវិញ', 'Use original');
  String get aiCleanFailed =>
      _t('មិនអាចសម្អាតរូបភាពបានទេ', 'Could not clean photo');
  String get aiPlanRequiredBadge => _t('កញ្ចប់ AI', 'AI Plan');
  String get aiPlanLockedHint => _t(
      'សម្រាប់ម្ចាស់ហាងប្រើកញ្ចប់ AI Assistant (\$5) ឬ Advanced (\$10)',
      'Available on AI Assistant (\$5) or Advanced (\$10) plan');
  String get aiPlanGateTitle =>
      _t('ដោះសោជំនួយការ AI សម្អាតរូបភាព', 'Unlock AI Photo Assistant');
  String get aiPlanGateBody => _t(
      'លុបផ្ទៃខាងក្រោយរញ៉េរញ៉ៃ និងបង្កើតរូបភាពទំនិញផ្ទៃពណ៌សបែបទំនើបដោយស្វ័យប្រវត្តិ។ មុខងារនេះសម្រាប់កញ្ចប់ AI Assistant (\$5/ខែ) និង Advanced (\$10/ខែ)។',
      'Automatically remove messy backgrounds and create modern white-background product photos. Included in AI Assistant (\$5/mo) and Advanced (\$10/mo) plans.');
  String get viewPlans => _t('មើលកញ្ចប់សេវា', 'View plans');

  // Debts
  String get debtsTitle => _t('បំណុលអតិថិជន', 'Customer debts');
  String get totalOwed => _t('អតិថិជនជំពាក់សរុប', 'Total owed to you');
  String get addCustomer => _t('បន្ថែមអតិថិជន', 'Add customer');
  String get customerName => _t('ឈ្មោះអតិថិជន', 'Customer name');
  String get firstDebt => _t('ជំពាក់ឥឡូវ (\$)', 'Owes now (\$)');
  String get addDebt => _t('ជំពាក់បន្ថែម', 'Add debt');
  String get receivePayment => _t('ទទួលប្រាក់សង', 'Receive payment');
  String get owes => _t('ជំពាក់', 'Owes');
  String get paidUp => _t('សងរួច', 'Paid up');
  String get paid => _t('បានសង', 'Paid');
  String get borrowed => _t('ជំពាក់', 'Credit');
  String get history => _t('ប្រវត្តិ', 'History');
  String get recordAsSale =>
      _t('បញ្ចូលទៅក្នុងការលក់ថ្ងៃនេះ', "Add to today's sales");
  String get recordAsSaleHelp => _t('ប្រាក់ដែលទទួលបាន នឹងរាប់ជាចំណូល។',
      'The money received is counted as sales income.');
  String get paymentTooBig =>
      _t('ចំនួនសងលើសពីបំណុល', 'Payment is more than the debt');
  String get noDebts => _t('មិនមានបំណុលទេ', 'No customer debts');
  String get noDebtsBody => _t(
      'កត់ត្រាអតិថិជនដែលជំពាក់ ដើម្បីកុំឱ្យភ្លេច។',
      'Write down customers who buy on credit so you never forget.');
  String get deleteCustomer => _t('លុបអតិថិជន', 'Delete customer');
  String get editCustomer => _t('កែអតិថិជន', 'Edit customer');

  // More
  String get dailyReport => _t('របាយការណ៍ប្រចាំថ្ងៃ', 'Daily report');
  String get suppliers => _t('អ្នកផ្គត់ផ្គង់', 'Suppliers');
  String get plans => _t('កញ្ចប់សេវា', 'Plans');
  String get language => _t('ភាសា', 'Language');
  String get exchangeRate => _t('អត្រាប្តូរប្រាក់', 'Exchange rate');
  String get exchangeRateHelp => _t(
      'ប្រើបម្លែងរៀលជាដុល្លារ សម្រាប់កំណត់ត្រាថ្មី។',
      'Used to convert riel to dollars for new records.');
  String get rielPerDollar => _t('រៀល ក្នុង 1 ដុល្លារ', 'Riel per \$1');
  String get loadSample => _t('ដាក់ទិន្នន័យគំរូ', 'Load sample data');
  String get loadSampleWarn => _t(
      'ទិន្នន័យបច្ចុប្បន្នទាំងអស់នឹងត្រូវជំនួសដោយទិន្នន័យគំរូ។',
      'All current data will be replaced with sample data.');
  String get resetAll => _t('លុបទិន្នន័យទាំងអស់', 'Delete all data');
  String get resetWarn => _t(
      'កំណត់ត្រា ស្តុក បំណុល និងអ្នកផ្គត់ផ្គង់ទាំងអស់នឹងត្រូវលុប។',
      'All records, stock, debts and suppliers will be deleted.');
  String get dataSection => _t('ទិន្នន័យ', 'Data');
  String get businessSection => _t('អាជីវកម្ម', 'Business');
  String get toolsSection => _t('ឧបករណ៍', 'Tools');
  String get continueLabel => _t('បន្ត', 'Continue');
  String get shopInfoTitle =>
      _t('ព័ត៌មានហាង និងកំណត់សម្គាល់', 'Shop info & owner notes');
  String get shopInfoSubtitle => _t(
      'ម្ចាស់ហាង អាសយដ្ឋាន ម៉ោងបើក និងកំណត់សម្គាល់សម្រាប់ AI',
      'Owner profile, hours & notes for AI');
  String get ownerName => _t('ឈ្មោះម្ចាស់ហាង', 'Owner name');
  String get businessType => _t('ប្រភេទអាជីវកម្ម', 'Business type');
  String get businessTypeHint =>
      _t('ឧ. ហាងលក់ចាប់ហួយ ហាងកាហ្វេ', 'e.g. Grocery, Cafe, Mini-mart');
  String get shopAddress => _t('ទីតាំង / អាសយដ្ឋាន', 'Shop address');
  String get shopHours => _t('ម៉ោងបើក-បិទ', 'Opening hours');
  String get shopHoursHint =>
      _t('ឧ. 07:00 - 21:00 រាល់ថ្ងៃ', 'e.g. 07:00 - 21:00 daily');
  String get ownerNotes => _t('កំណត់សម្គាល់ម្ចាស់ហាង', 'Owner shop notes');
  String get ownerNotesHint => _t(
      'សរសេរគោលការណ៍លក់ ការបញ្ចុះតម្លៃ កំណត់ចំណាំស្តុក ឬព័ត៌មានហាង — Angkor Intelligence នឹងវិភាគទាំងអស់នេះ។',
      'Write shop policies, promotions, stock reminders, or anything you want Angkor Intelligence to know.');
  String get aiSettingsTitle => 'Angkor Intelligence (AI)';
  String get aiSettingsSubtitle =>
      _t('កំណត់ Groq API key និងម៉ូដែល AI', 'Groq API key & AI model');
  String get groqApiKey => 'Groq API Key';
  String get groqApiKeyHint => _t('បញ្ចូល gsk_...', 'Paste gsk_...');
  String get aiModel => _t('ម៉ូដែល AI', 'AI Model');
  String get testConnection => _t('សាកល្បងការតភ្ជាប់', 'Test connection');
  String get connectionOk =>
      _t('តភ្ជាប់ Groq AI បានជោគជ័យ', 'Connected to Groq AI');
  String get connectionFailed => _t('តភ្ជាប់មិនបាន', 'Connection failed');
  String get usingBuildKey => _t(
      'កំពុងប្រើ key ពីការកំណត់មូលដ្ឋាន (.env)',
      'Using key from local build config (.env)');
  String get usingCustomKey => _t(
      'កំពុងប្រើ key ដែលរក្សាទុកក្នុងកម្មវិធី',
      'Using custom key saved on device');
  String get noApiKeySet => _t(
      'មិនទាន់មាន key — កំពុងប្រើប្រព័ន្ធគ្មានអ៊ីនធឺណិត',
      'No key set — running in offline mode');
  String get clearCustomKey => _t('លុប key ផ្ទាល់ខ្លួន', 'Clear custom key');

  // Report
  String get reportTitle => _t('របាយការណ៍', 'Report');
  String get reportSubtitle => _t(
      'ប្រាក់ចំណូល ចំណាយ ចំណេញ និងការនាំចេញ',
      'Revenue, expenses, P&L & export');
  String get newBadge => _t('ថ្មី', 'NEW');
  String get reportPeriodToday => _t('ថ្ងៃនេះ', 'Today');
  String get reportPeriod7d => _t('៧ថ្ងៃ', '7D');
  String get reportPeriodMonth => _t('ខែនេះ', 'Month');
  String get reportPeriodCustom => _t('កំណត់ថ្ងៃ', 'Custom');
  String get selectDateRange => _t('ជ្រើសរើសកាលបរិច្ឆេទ', 'Select date range');
  String get periodSummary => _t('សង្ខេបរយៈពេល', 'Period summary');
  String get profitAndLoss => _t('ចំណូល និងចំណាយ (P&L)', 'Profit & loss');
  String get grossSales => _t('ការលក់សរុប', 'Gross sales');
  String get estCostOfGoods =>
      _t('ថ្លៃដើមទំនិញ (ប៉ាន់ស្មាន)', 'Cost of goods (est.)');
  String get grossProfitEst =>
      _t('ចំណេញដុល (ប៉ាន់ស្មាន)', 'Gross profit (est.)');
  String get netProfit => _t('ចំណេញសុទ្ធ', 'Net profit');
  String get netLoss => _t('ខាតសុទ្ធ', 'Net loss');
  String get cogsEstimateNote => _t(
      'គណនាពីតម្លៃដើមទំនិញក្នុងស្តុកដែលបានកត់ត្រា។',
      'Estimated from recorded stock item costs.');
  String get revenueTrend => _t('និន្នាការចំណូល និងចំណាយ', 'Revenue & expense trend');
  String get lineAnalysisTitle => _t('ការវិភាគក្រាហ្វបន្ទាត់', 'Trend analysis');
  String get roundedChartTitle => _t('ក្រាហ្វរង្វង់របាយការណ៍', 'Breakdown chart');
  String get reportDetailsTitle => _t('ព័ត៌មានលម្អិតរបាយការណ៍', 'Report details');
  String get salesMix => _t('ការលក់', 'Sales mix');
  String get expenseMix => _t('ចំណាយ', 'Expense mix');
  String get currencyMix => _t('ការបែងចែករូបិយប័ណ្ណ', 'Currency mix');
  String get usdRecords => _t('ដុល្លារ (USD)', 'US Dollar (USD)');
  String get khrRecords => _t('រៀល (KHR)', 'Khmer Riel (KHR)');
  String get rankBySales => _t('ការលក់', 'Sales');
  String get rankByQty => _t('ចំនួន', 'Qty');
  String get rankByProfit => _t('ចំណេញ', 'Profit');
  String get expensesByCategory => _t('ចំណាយតាមប្រភេទ', 'Expenses by category');
  String get noExpensesInPeriod =>
      _t('គ្មានចំណាយក្នុងរយៈពេលនេះទេ', 'No expenses in this period');
  String get noProductSalesInPeriod => _t(
      'គ្មានការលក់ទំនិញពីស្តុកក្នុងរយៈពេលនេះទេ',
      'No product sales in this period');
  String get inventoryAndDebts => _t('ស្តុក និងបំណុល', 'Inventory & receivables');
  String get exportAndShare => _t('នាំចេញ និងចែករំលែក', 'Export & share');
  String get exportCsv => _t('នាំចេញ CSV', 'Export CSV');
  String get copyCsv => _t('ចម្លង CSV', 'Copy CSV');
  String get csvCopied => _t('បានចម្លងទិន្នន័យ CSV', 'CSV copied to clipboard');
  String csvSaved(String name) => _t('បានរក្សាទុក $name', 'Saved $name');
  String get csvPreviewTitle => _t('ទិន្នន័យ CSV របាយការណ៍', 'Report CSV export');
  String suppliersCount(int n) =>
      _t('$n អ្នកផ្គត់ផ្គង់', '$n ${n == 1 ? 'supplier' : 'suppliers'}');
  String openOrdersCount(int n) => _t('$n កំពុងបើក', '$n open');
  String get noOpenOrders => _t('ម៉ឺនុយ QR', 'QR Menu');
  String get customizeShop => _t('ព័ត៌មាន & កំណត់ចំណាំ', 'Profile & notes');
  String get configureAi => _t('ម៉ូដែល & API', 'Model & API');
  String get appPreferences => _t('ទិន្នន័យ & ប្រព័ន្ធ', 'Data & system');
  String get shareTelegram => _t('ចែករំលែកទៅ Telegram', 'Share to Telegram');
  String get copyText => _t('ចម្លងអត្ថបទ', 'Copy text');
  String get copied => _t('បានចម្លង', 'Copied');
  String get telegramFailed => _t('បើក Telegram មិនបាន។ អត្ថបទត្រូវបានចម្លងហើយ។',
      'Could not open Telegram. The text was copied instead.');
  String get transactions => _t('ចំនួនកំណត់ត្រា', 'Records');
  String get topProducts => _t('ទំនិញលក់ដាច់', 'Best sellers');
  String get lowStockTitle => _t('ស្តុកជិតអស់', 'Low stock');
  String get whoOwes => _t('អ្នកជំពាក់', 'Who owes you');
  String get previousDay => _t('ថ្ងៃមុន', 'Previous day');
  String get nextDay => _t('ថ្ងៃបន្ទាប់', 'Next day');

  // Suppliers
  String get addSupplier => _t('បន្ថែមអ្នកផ្គត់ផ្គង់', 'Add supplier');
  String get editSupplier => _t('កែអ្នកផ្គត់ផ្គង់', 'Edit supplier');
  String get supplierName => _t('ឈ្មោះអ្នកផ្គត់ផ្គង់', 'Supplier name');
  String get supplies => _t('ផ្គត់ផ្គង់អ្វីខ្លះ', 'What they supply');
  String get noSuppliers => _t('មិនទាន់មានអ្នកផ្គត់ផ្គង់', 'No suppliers yet');
  String get noSuppliersBody => _t(
      'រក្សាទុកលេខទូរសព្ទអ្នកផ្គត់ផ្គង់ ដើម្បីបញ្ជាទិញបានលឿន។',
      'Keep supplier phone numbers handy to reorder fast.');

  // Plans
  String get plansBeta => _t(
      'កំណែសាកល្បង៖ អ្នកអាចប្តូរកញ្ចប់សេវាដើម្បីសាកល្បងមុខងារបានភ្លាមៗ។ តម្លៃខាងក្រោមជាការស្នើប៉ុណ្ណោះ។',
      'Beta: switch between plans to test features immediately. Prices below are proposals only.');
  String get currentPlan => _t('កំពុងប្រើ', 'Current');
  String get activatePlan => _t('ជ្រើសរើសកញ្ចប់នេះ', 'Switch to this plan');
  String planActivated(String name) =>
      _t('បានប្តូរទៅកញ្ចប់ $name', 'Switched to $name plan');
  String get perMonth => _t('/ខែ', '/month');
  String planName(SubscriptionPlan p) => switch (p) {
        SubscriptionPlan.basic => _t('មូលដ្ឋាន', 'Basic'),
        SubscriptionPlan.stockReports => _t('ស្តុក និងរបាយការណ៍', 'Stock & Reports'),
        SubscriptionPlan.aiAssistant => _t('ជំនួយការ AI', 'AI Assistant'),
        SubscriptionPlan.advanced => _t('គ្រប់គ្រងកម្រិតខ្ពស់', 'Advanced'),
      };
  List<(SubscriptionPlan, String, String, List<String>)> get planList => [
        (
          SubscriptionPlan.basic,
          planName(SubscriptionPlan.basic),
          '\$0',
          [
            _t('កត់ត្រាការលក់ និងចំណាយ', 'Sales & expense records'),
            _t('គណនាចំណេញ', 'Profit calculation'),
            _t('បំណុលអតិថិជន', 'Customer debts'),
          ]
        ),
        (
          SubscriptionPlan.stockReports,
          planName(SubscriptionPlan.stockReports),
          '\$3',
          [
            _t('តាមដានស្តុក', 'Stock tracking'),
            _t('របាយការណ៍ប្រចាំថ្ងៃ', 'Daily reports'),
            _t('អ្នកផ្គត់ផ្គង់', 'Suppliers'),
          ]
        ),
        (
          SubscriptionPlan.aiAssistant,
          planName(SubscriptionPlan.aiAssistant),
          '\$5',
          [
            _t('សម្អាតផ្ទៃរូបភាពទំនិញដោយ AI', 'AI product photo white-background cleanup'),
            _t('កត់ត្រាដោយសំឡេងខ្មែរ', 'Khmer voice records'),
            _t('សួរសំណួរ AI', 'Ask the AI'),
            _t('ការណែនាំអាជីវកម្ម', 'Business advice'),
          ]
        ),
        (
          SubscriptionPlan.advanced,
          planName(SubscriptionPlan.advanced),
          '\$10',
          [
            _t('រួមបញ្ចូលជំនួយការ AI រូបភាពទំនិញ', 'Includes AI product photo studio'),
            _t('ថតបង្កាន់ដៃ', 'Receipt photos'),
            _t('ផ្ញើរបាយការណ៍ទៅ Telegram', 'Telegram reports'),
            _t('មុខងារថ្មីៗមុនគេ', 'New features first'),
          ]
        ),
      ];

  // Dates
  static const _kmMonths = [
    'មករា', 'កុម្ភៈ', 'មីនា', 'មេសា', 'ឧសភា', 'មិថុនា',
    'កក្កដា', 'សីហា', 'កញ្ញា', 'តុលា', 'វិច្ឆិកា', 'ធ្នូ',
  ];
  static const _enMonths = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  static const _kmDays = [
    'ច័ន្ទ', 'អង្គារ', 'ពុធ', 'ព្រហស្បតិ៍', 'សុក្រ', 'សៅរ៍', 'អាទិត្យ',
  ];
  static const _enDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  String monthYear(DateTime d) => km
      ? 'ខែ${_kmMonths[d.month - 1]} ${d.year}'
      : '${_enMonths[d.month - 1]} ${d.year}';
  String weekdayShort(DateTime d) =>
      km ? _kmDays[d.weekday - 1] : _enDays[d.weekday - 1];
  String fullDate(DateTime d) => km
      ? 'ថ្ងៃ${_kmDays[d.weekday - 1]} ទី${d.day} ខែ${_kmMonths[d.month - 1]} ${d.year}'
      : '${_enDays[d.weekday - 1]}, ${d.day} ${_enMonths[d.month - 1]} ${d.year}';
  String shortDate(DateTime d) => km
      ? '${d.day} ${_kmMonths[d.month - 1]}'
      : '${d.day} ${_enMonths[d.month - 1].substring(0, 3)}';
  String time(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  /// "Today", "Yesterday" or the full date.
  String dayLabel(DateTime d, DateTime now) {
    final a = DateTime(d.year, d.month, d.day);
    final b = DateTime(now.year, now.month, now.day);
    final diff = DateTime.utc(b.year, b.month, b.day)
        .difference(DateTime.utc(a.year, a.month, a.day))
        .inDays;
    if (diff == 0) return today;
    if (diff == 1) return yesterday;
    return fullDate(d);
  }

  String typeLabel(TxnType t) => t == TxnType.sale ? sale : expense;

  // Recommendations
  String tipText(Tip tip) {
    final shown = tip.names.take(3).join(', ');
    final names = tip.names.length > 3 ? '$shown …' : shown;
    switch (tip.kind) {
      case TipKind.noRecordToday:
        return _t(
            'អ្នកមិនទាន់កត់ត្រាការលក់ថ្ងៃនេះទេ។ កត់ត្រាឥឡូវ ដើម្បីកុំឱ្យភ្លេច។',
            "You haven't recorded today's sales yet. Record now so you don't forget.");
      case TipKind.lowStock:
        return _t(
            '$names ជិតអស់ស្តុកហើយ។ គួរបញ្ជាទិញបន្ថែមឆាប់ៗ ដើម្បីកុំខកការលក់។',
            "$names ${tip.names.length == 1 ? 'is' : 'are'} running low. Reorder soon so you don't miss sales.");
      case TipKind.debts:
        return _t(
            'អតិថិជនជំពាក់អ្នកសរុប ${Money.usd(tip.cents)}។ ${tip.names.first} ជំពាក់ច្រើនជាងគេ — គួររំលឹកដោយសុភាព។',
            'Customers owe you ${Money.usd(tip.cents)} in total. ${tip.names.first} owes the most — a polite reminder could help.');
      case TipKind.loss:
        return _t(
            'ខែនេះអ្នកខាត ${Money.usd(tip.cents)}។ ពិនិត្យចំណាយធំៗ ហើយកាត់បន្ថយអ្វីដែលមិនចាំបាច់។',
            'You are at a loss of ${Money.usd(tip.cents)} this month. Check your biggest expenses and cut what is not needed.');
      case TipKind.highExpenses:
        return _t(
            'ចំណាយខែនេះស្មើ ${tip.percent}% នៃការលក់។ ព្យាយាមរកអ្នកផ្គត់ផ្គង់ថោកជាង ឬពិនិត្យតម្លៃលក់ឡើងវិញ។',
            'Expenses are ${tip.percent}% of sales this month. Look for cheaper suppliers or review your prices.');
      case TipKind.profitUp:
        return _t(
            'ល្អណាស់! ចំណេញខែនេះកើនឡើង ${tip.percent}% ធៀបនឹងរយៈពេលដូចគ្នាខែមុន។',
            'Great! Profit is up ${tip.percent}% compared with the same days last month.');
      case TipKind.profitDown:
        return _t(
            'ចំណេញខែនេះធ្លាក់ចុះ ${tip.percent}% ធៀបនឹងរយៈពេលដូចគ្នាខែមុន។ ពិនិត្យមើលការលក់ និងចំណាយ។',
            'Profit is down ${tip.percent}% compared with the same days last month. Review your sales and expenses.');
      case TipKind.bestSeller:
        return _t(
            '${tip.names.first} លក់ដាច់ជាងគេខែនេះ (${Money.usd(tip.cents)})។ ត្រូវប្រាកដថាមានស្តុកគ្រប់គ្រាន់ជានិច្ច។',
            '${tip.names.first} is your best seller this month (${Money.usd(tip.cents)}). Make sure it is always in stock.');
      case TipKind.goodStart:
        return _t('កត់ត្រាជារៀងរាល់ថ្ងៃ ដើម្បីទទួលបានការណែនាំកាន់តែច្បាស់។',
            'Record every day to get clearer recommendations.');
    }
  }
}
