import 'package:flutter/widgets.dart';

import '../app_scope.dart';
import 'menu_models.dart';
import 'order_engine.dart';
import 'remote/menu_remote.dart';

/// Text for the Digital Menu screens, Khmer first then English.
/// Kept separate from the main strings file so the two modules can change
/// independently.
class MS {
  const MS(this.km);
  final bool km;

  String _t(String khmer, String english) => km ? khmer : english;

  // Hub
  String get title => _t('ម៉ឺនុយឌីជីថល', 'Digital menu');
  String get toolTitle => _t('ម៉ឺនុយ និងការកុម្ម៉ង់', 'Menu & orders');
  String get toolSubtitle => _t('ម៉ឺនុយ QR តុ និងការកុម្ម៉ង់',
      'QR menu, tables and orders');
  String get tabOrders => _t('ការកុម្ម៉ង់', 'Orders');
  String get tabMenu => _t('ម៉ឺនុយ', 'Menu');
  String get tabTables => _t('តុ', 'Tables');
  String get kitchen => _t('ផ្ទះបាយ', 'Kitchen');
  String get settings => _t('ការកំណត់', 'Settings');
  String get preview => _t('មើលដូចអតិថិជន', 'Preview as customer');
  String get loading => _t('កំពុងបើក…', 'Loading…');
  String get loadFailed =>
      _t('មិនអាចបើកម៉ឺនុយបានទេ', 'Could not open the menu');
  String get retry => _t('ព្យាយាមម្តងទៀត', 'Try again');
  String get orderingPaused => _t('បានផ្អាកការកុម្ម៉ង់ថ្មី',
      'New orders are paused');
  String get resume => _t('បើកវិញ', 'Resume');

  // Menu tab
  String get emptyMenuTitle => _t('បង្កើតម៉ឺនុយរបស់អ្នក', 'Create your menu');
  String get emptyMenuBody => _t(
      'បន្ថែមប្រភេទ (ឧ. កាហ្វេ តែ អាហារ) រួចបន្ថែមមុខម្ហូបជាមួយតម្លៃ និងជម្រើស។',
      'Add categories (e.g. Coffee, Tea, Food), then add items with prices and options.');
  String get addCategory => _t('បន្ថែមប្រភេទ', 'Add category');
  String get addItem => _t('បន្ថែមមុខម្ហូប', 'Add item');
  String get loadSample => _t('ប្រើម៉ឺនុយហាងកាហ្វេគំរូ', 'Use example café menu');
  String get categoryName => _t('ឈ្មោះប្រភេទ', 'Category name');
  String get rename => _t('ប្តូរឈ្មោះ', 'Rename');
  String get hideFromMenu => _t('លាក់ពីម៉ឺនុយ', 'Hide from menu');
  String get showOnMenu => _t('បង្ហាញលើម៉ឺនុយ', 'Show on menu');
  String get moveUp => _t('ផ្លាស់ឡើងលើ', 'Move up');
  String get moveDown => _t('ផ្លាស់ចុះក្រោម', 'Move down');
  String get duplicate => _t('ចម្លង', 'Duplicate');
  String get hidden => _t('លាក់', 'Hidden');
  String get draft => _t('ព្រាង', 'Draft');
  String get soldOut => _t('អស់', 'Sold out');
  String get available => _t('មានលក់', 'Available');
  String get categoryNotEmpty => _t(
      'សូមផ្លាស់ ឬលុបមុខម្ហូបក្នុងប្រភេទនេះជាមុនសិន។',
      'Move or delete the items in this category first.');
  String get noItemsInCategory =>
      _t('មិនទាន់មានមុខម្ហូបទេ', 'No items yet');
  String get duplicated => _t('បានចម្លងជាព្រាង — កែហើយបោះពុម្ពផ្សាយ',
      'Copied as a draft — edit it, then publish');
  String get needCategoryFirst =>
      _t('សូមបន្ថែមប្រភេទជាមុនសិន', 'Add a category first');

  // Item editor
  String get newItem => _t('មុខម្ហូបថ្មី', 'New item');
  String get editItem => _t('កែមុខម្ហូប', 'Edit item');
  String get nameKm => _t('ឈ្មោះ (ខ្មែរ)', 'Name (Khmer)');
  String get nameEn => _t('ឈ្មោះ (អង់គ្លេស)', 'Name (English)');
  String get descKm => _t('ការពិពណ៌នា (ខ្មែរ)', 'Description (Khmer)');
  String get descEn => _t('ការពិពណ៌នា (អង់គ្លេស)', 'Description (English)');
  String get nameOneLanguage => _t('សូមបំពេញឈ្មោះយ៉ាងហោចណាស់មួយភាសា',
      'Enter a name in at least one language');
  String get price => _t('តម្លៃ', 'Price');
  String get category => _t('ប្រភេទ', 'Category');
  String get photo => _t('រូបភាព', 'Photo');
  String get addPhoto => _t('បន្ថែមរូបភាព', 'Add photo');
  String get changePhoto => _t('ប្តូររូបភាព', 'Change photo');
  String get camera => _t('កាមេរ៉ា', 'Camera');
  String get gallery => _t('រូបភាព', 'Gallery');
  String get removePhoto => _t('ដករូបចេញ', 'Remove photo');
  String get samplePhotos => _t('រូបភាពគំរូ', 'Sample photos');
  String get chooseSamplePhoto =>
      _t('ជ្រើសរូបភាពគំរូ', 'Choose a sample photo');
  String get photoFailed =>
      _t('មិនអាចយករូបភាពបានទេ', 'Could not get the photo');
  String get availableHelp => _t('បិទនៅពេលអស់ពីហាងថ្ងៃនេះ',
      'Turn off when it runs out today');
  String get published => _t('បង្ហាញលើម៉ឺនុយ', 'Show on menu');
  String get publishedHelp => _t('បិទដើម្បីទុកជាព្រាង',
      'Turn off to keep it as a draft');
  String get linkStock => _t('ភ្ជាប់ទៅស្តុក', 'Link to stock');
  String get linkStockHelp => _t(
      'ពេលបញ្ចប់ការកុម្ម៉ង់ ស្តុកនៃទំនិញនេះនឹងថយចុះដោយស្វ័យប្រវត្តិ។',
      'When an order is completed, this product\'s stock goes down automatically.');
  String get notLinked => _t('មិនភ្ជាប់', 'Not linked');
  String get options => _t('ជម្រើស', 'Options');
  String get optionsHelp => _t('ឧ. ទំហំ ស្ករ ទឹកកក ការបន្ថែម',
      'e.g. size, sugar, ice, add-ons');
  String get addOption => _t('បន្ថែមជម្រើស', 'Add option');
  String get presetSize => _t('ទំហំ (តូច/មធ្យម/ធំ)', 'Size (S/M/L)');
  String get presetSugar => _t('កម្រិតស្ករ', 'Sugar level');
  String get presetIce => _t('ទឹកកក', 'Ice');
  String get presetExtras => _t('បន្ថែមកាហ្វេ/ទឹកដោះគោ', 'Extra shot / milk');
  String get customOption => _t('ជម្រើសផ្ទាល់ខ្លួន', 'Custom option');
  String get itemSaved => _t('បានរក្សាទុកមុខម្ហូប', 'Item saved');

  // Option group editor
  String get optionName => _t('ឈ្មោះជម្រើស', 'Option name');
  String get requiredChoice =>
      _t('អតិថិជនត្រូវតែជ្រើស', 'Customer must choose');
  String get maxChoices => _t('ជ្រើសបានច្រើនបំផុត', 'Max choices');
  String get choices => _t('ជម្រើសរង', 'Choices');
  String get addChoice => _t('បន្ថែមជម្រើសរង', 'Add choice');
  String get extraPrice => _t('តម្លៃបន្ថែម', 'Extra price');
  String get defaultChoice => _t('ជ្រើសស្រាប់', 'Default');
  String get atLeastOneChoice =>
      _t('សូមបន្ថែមជម្រើសរងយ៉ាងហោចណាស់មួយ', 'Add at least one choice');
  String get tooManyDefaults => _t('ជម្រើសស្រាប់ច្រើនពេក',
      'Too many default choices');
  String get removeOption => _t('ដកជម្រើសចេញ', 'Remove option');
  String pickUpTo(int n) =>
      n == 1 ? _t('ជ្រើសមួយ', 'Pick one') : _t('ជ្រើសរហូតដល់ $n', 'Pick up to $n');
  String get requiredTag => _t('ចាំបាច់', 'Required');
  String get optionalTag => _t('មិនចាំបាច់', 'Optional');

  // Tables
  String get emptyTablesTitle => _t('បន្ថែមតុ', 'Add your tables');
  String get emptyTablesBody => _t(
      'តុនីមួយៗមានកូដ QR ផ្ទាល់ខ្លួន ដើម្បីដឹងថាការកុម្ម៉ង់មកពីតុណា។',
      'Each table gets its own QR code so you know where every order comes from.');
  String get addTable => _t('បន្ថែមតុ', 'Add table');
  String get addTables => _t('បន្ថែមតុច្រើន', 'Add several tables');
  String get tableName => _t('ឈ្មោះតុ', 'Table name');
  String get tablePrefix => _t('ពាក្យនាំមុខ', 'Name prefix');
  String get howMany => _t('ចំនួន', 'How many');
  String get area => _t('តំបន់', 'Area');
  String get areaHint => _t('ឧ. ខាងក្នុង ខាងក្រៅ', 'e.g. Inside, Terrace');
  String get active => _t('ទទួលការកុម្ម៉ង់', 'Taking orders');
  String get inactive => _t('បិទ', 'Off');
  String get qrCode => _t('កូដ QR', 'QR code');
  String get openQrMenu => _t('បើកម៉ឺនុយ QR', 'Open QR menu');
  String get tapQrToTest => _t(
      'ចុចកូដ QR ឬប៊ូតុងខាងក្រោមដើម្បីសាកល្បងកុម្ម៉ង់លើទូរស័ព្ទនេះ',
      'Tap the QR code or button below to test ordering on this phone');
  String get qrOpenFailed =>
      _t('មិនអាចបើកតំណភ្ជាប់ QR បានទេ', 'Could not open the QR link');
  String get newQr => _t('បង្កើតកូដ QR ថ្មី', 'Make a new QR code');
  String get newQrBody => _t(
      'កូដ QR ចាស់ដែលបានបោះពុម្ពសម្រាប់តុនេះនឹងលែងដំណើរការ។',
      'The old printed QR code for this table will stop working.');
  String get newQrDone => _t('បានបង្កើតកូដ QR ថ្មី', 'New QR code made');
  String get copyLink => _t('ចម្លងតំណ', 'Copy link');
  String get linkCopied => _t('បានចម្លងតំណ', 'Link copied');
  String get qrNotSetUpTitle =>
      _t('មិនទាន់ភ្ជាប់ការកុម្ម៉ង់តាមអ៊ីនធឺណិត', 'Online ordering not set up');
  String get qrNotSetUpBody => _t(
      'ដើម្បីឲ្យអតិថិជនស្កេន QR ហើយកុម្ម៉ង់ពីទូរសព្ទខ្លួនឯង ម៉ឺនុយត្រូវការម៉ាស៊ីនមេអនឡាញ។ '
          'ពេលនេះ បុគ្គលិកអាចទទួលការកុម្ម៉ង់សម្រាប់តុនីមួយៗនៅលើទូរសព្ទនេះ។',
      'For customers to scan a QR code and order from their own phone, the menu needs an online server. '
          'For now, staff can take orders for each table on this phone.');
  String get qrOnTitle =>
      _t('ការកុម្ម៉ង់តាម QR បានបើក', 'QR ordering is on');
  String get qrOnBody => _t(
      'អតិថិជនដែលភ្ជាប់ Wi-Fi ហាងរបស់អ្នក ស្កេនកូដ QR លើតុ ដើម្បីកុម្ម៉ង់។ សូមទុក KBI បើកនៅលើទូរសព្ទនេះ។',
      'Customers on your shop Wi-Fi scan the QR code on their table to order. Keep KBI open on this phone.');
  String get qrOnHostedBody => _t(
      'អតិថិជនស្កេនកូដ QR លើតុ ដើម្បីកុម្ម៉ង់ពីទូរសព្ទរបស់ពួកគេ។',
      'Customers scan the QR code on their table to order from their own phone.');
  String get qrPrintTip => _t(
      'ប្រសិនបើអ្នកប្តូរ Wi-Fi សូមបោះពុម្ពកូដ QR ម្តងទៀត។',
      'If you change to another Wi-Fi, print the QR codes again.');
  String get qrStarting =>
      _t('កំពុងរៀបចំការកុម្ម៉ង់តាម QR…', 'Getting QR ordering ready…');
  String get qrNoWifiTitle =>
      _t('ភ្ជាប់ទូរសព្ទនេះទៅ Wi-Fi', 'Connect this phone to Wi-Fi');
  String get qrNoWifiBody => _t(
      'បើក Wi-Fi ហើយភ្ជាប់ទៅ Wi-Fi របស់ហាង។ អតិថិជនភ្ជាប់ Wi-Fi ដូចគ្នា ដើម្បីកុម្ម៉ង់តាម QR។',
      'Turn on Wi-Fi and join your shop\'s Wi-Fi. Customers join the same Wi-Fi to order by QR.');
  String get qrFailedTitle =>
      _t('មិនអាចបើកការកុម្ម៉ង់តាម QR បានទេ', 'QR ordering could not start');
  String get qrFailedBody => _t(
      'សូមបិទ KBI ហើយបើកម្តងទៀត។', 'Close KBI and open it again.');

  // Settings
  String get acceptOrders => _t('ទទួលការកុម្ម៉ង់ថ្មី', 'Accept new orders');
  String get acceptOrdersHelp => _t('បិទពេលផ្ទះបាយបិទ ឬរវល់ពេក',
      'Turn off when the kitchen is closed or too busy');
  String get onlineOrdering => _t('ការកុម្ម៉ង់អនឡាញ', 'Online ordering');
  String get onlineOrderingHelp => _t(
      'ភ្ជាប់ហាងរបស់អ្នកដើម្បីទទួលការកុម្ម៉ង់តាម QR និងគេហទំព័រ។',
      'Connect your shop to receive QR and web orders.');
  String get email => _t('អ៊ីមែល', 'Email');
  String get invalidEmail =>
      _t('សូមបញ្ចូលអ៊ីមែលត្រឹមត្រូវ', 'Enter a valid email');
  String get sendCode => _t('ផ្ញើកូដ', 'Send code');
  String get resendCode => _t('ផ្ញើកូដម្តងទៀត', 'Resend code');
  String get codeSent => _t(
      'បានផ្ញើកូដ ៦ ខ្ទង់ទៅអ៊ីមែលរបស់អ្នក',
      'Sent a 6-digit code to your email');
  String get devCodeFilled => _t(
      'ម៉ាស៊ីនមេសាកល្បង៖ បានបំពេញកូដឱ្យអ្នករួចហើយ ចុច «ចូលគណនី»',
      'Test server: the code was filled in for you. Tap Sign in.');
  String get signInCode => _t('កូដ ៦ ខ្ទង់', '6-digit code');
  String get invalidCode =>
      _t('សូមបញ្ចូលកូដ ៦ ខ្ទង់', 'Enter the 6-digit code');
  String get signIn => _t('ចូលគណនី', 'Sign in');
  String get signOut => _t('ចាកចេញ', 'Sign out');
  String get signedInAs => _t('បានចូលជា', 'Signed in as');
  String get shopLink => _t('តំណម៉ឺនុយហាង', 'Shop menu link');
  String get publishStatus => _t('ការផ្សព្វផ្សាយម៉ឺនុយ', 'Menu sync');
  String get publishedStatus => _t('បានផ្សព្វផ្សាយ', 'Published');
  String get publishingStatus => _t('កំពុងផ្សព្វផ្សាយ…', 'Publishing…');
  String get notPublishedStatus =>
      _t('មិនទាន់បានផ្សព្វផ្សាយ', 'Not published yet');
  String get publishNow => _t('ផ្សព្វផ្សាយឥឡូវ', 'Publish now');
  String get cantReachOnline => _t(
      'មិនអាចភ្ជាប់ការកុម្ម៉ង់អនឡាញបានទេ — កំពុងព្យាយាមម្តងទៀត',
      "Can't reach online orders — retrying");
  String get saveOfflineTitle =>
      _t('មិនអាចភ្ជាប់អ៊ីនធឺណិត', "Can't reach online server");
  String get saveOfflineBody => _t(
      'រក្សាទុកការកុម្ម៉ង់នេះតែលើទូរសព្ទនេះទេ? វានឹងមិនផ្ញើទៅម៉ាស៊ីនមេអនឡាញទេ។',
      'Save this order on this phone only? It will not be sent to the online server.');
  String get saveOnPhoneOnly =>
      _t('រក្សាទុកលើទូរសព្ទនេះតែប៉ុណ្ណោះ', 'Save on this phone only');

  // Ordering (staff + customer view)
  String get newOrder => _t('ការកុម្ម៉ង់ថ្មី', 'New order');
  String get search => _t('ស្វែងរក', 'Search');
  String get noResults => _t('រកមិនឃើញ', 'Nothing found');
  String get all => _t('ទាំងអស់', 'All');
  String get addToOrder => _t('បន្ថែម', 'Add');
  String addToOrderPrice(String p) => _t('បន្ថែម · $p', 'Add · $p');
  String get specialInstructions =>
      _t('សំណូមពរពិសេស', 'Special instructions');
  String get instructionsHint =>
      _t('ឧ. មិនដាក់ម្ទេស', 'e.g. No chilli');
  String get chooseRequired => _t('សូមជ្រើសជម្រើសដែលចាំបាច់',
      'Please choose the required options');
  String get cart => _t('ការកុម្ម៉ង់', 'Order');
  String viewCart(int n) => _t('មើលការកុម្ម៉ង់ ($n)', 'View order ($n)');
  String get emptyCart => _t('មិនទាន់មានមុខម្ហូបទេ', 'No items yet');
  String get dineIn => _t('ញ៉ាំនៅហាង', 'Dine in');
  String get takeaway => _t('ខ្ចប់', 'Takeaway');
  String get chooseTable => _t('ជ្រើសតុ', 'Choose table');
  String get noTable => _t('គ្មានតុ', 'No table');
  String get customerName => _t('ឈ្មោះអតិថិជន', 'Customer name');
  String get orderNote => _t('កំណត់សម្គាល់', 'Note');
  String get total => _t('សរុប', 'Total');
  String get placeOrder => _t('ដាក់ការកុម្ម៉ង់', 'Place order');
  String orderPlaced(String ticket) =>
      _t('បានដាក់ការកុម្ម៉ង់ $ticket', 'Order $ticket placed');
  String get alreadyPlaced => _t('ការកុម្ម៉ង់នេះបានដាក់រួចហើយ',
      'This order was already placed');
  String get previewBanner => _t(
      'នេះជារបៀបដែលអតិថិជនឃើញម៉ឺនុយរបស់អ្នក។ មិនអាចដាក់ការកុម្ម៉ង់ពីទីនេះបានទេ។',
      'This is how customers see your menu. Orders can\'t be placed from preview.');
  String get emptyCustomerMenu => _t('ម៉ឺនុយមិនទាន់មានមុខម្ហូបទេ',
      'The menu has no items yet');
  String get from => _t('ចាប់ពី', 'from');

  // Orders tab
  String get noOrdersTitle => _t('មិនទាន់មានការកុម្ម៉ង់', 'No open orders');
  String get noOrdersBody => _t(
      'ចុច «ការកុម្ម៉ង់ថ្មី» ដើម្បីទទួលការកុម្ម៉ង់ពីអតិថិជន។',
      'Tap “New order” to take a customer\'s order.');
  String get groupNew => _t('ថ្មី — ត្រូវទទួល', 'New — needs accepting');
  String get groupKitchen => _t('កំពុងរៀបចំ', 'In the kitchen');
  String get groupReady => _t('រួចរាល់', 'Ready');
  String get groupServed => _t('បានបម្រើ — រង់ចាំបង់ប្រាក់',
      'Served — waiting for payment');
  String get finishedToday => _t('បានបញ្ចប់ថ្ងៃនេះ', 'Finished today');
  String minutesAgo(int m) => m < 1
      ? _t('ឥឡូវនេះ', 'just now')
      : m < 60
          ? _t('$m នាទីមុន', '$m min ago')
          : _t('${m ~/ 60} ម៉ោងមុន', '${m ~/ 60} h ago');
  String items(int n) => _t('$n មុខ', '$n item${n == 1 ? '' : 's'}');
  String table(String name) => _t('តុ $name', 'Table $name');

  String status(OrderStatus s) => switch (s) {
        OrderStatus.newOrder => _t('ថ្មី', 'New'),
        OrderStatus.accepted => _t('បានទទួល', 'Accepted'),
        OrderStatus.rejected => _t('បានបដិសេធ', 'Rejected'),
        OrderStatus.preparing => _t('កំពុងរៀបចំ', 'Preparing'),
        OrderStatus.ready => _t('រួចរាល់', 'Ready'),
        OrderStatus.served => _t('បានបម្រើ', 'Served'),
        OrderStatus.completed => _t('បានបញ្ចប់', 'Completed'),
        OrderStatus.cancelled => _t('បានបោះបង់', 'Cancelled'),
      };

  /// Label of the button that moves an order to [s].
  String action(OrderStatus s) => switch (s) {
        OrderStatus.accepted => _t('ទទួល', 'Accept'),
        OrderStatus.rejected => _t('បដិសេធ', 'Reject'),
        OrderStatus.preparing => _t('ចាប់ផ្តើមធ្វើ', 'Start preparing'),
        OrderStatus.ready => _t('រួចរាល់', 'Mark ready'),
        OrderStatus.served => _t('បានបម្រើ', 'Mark served'),
        OrderStatus.completed => _t('គិតលុយ និងបញ្ចប់', 'Take payment'),
        OrderStatus.cancelled => _t('បោះបង់ការកុម្ម៉ង់', 'Cancel order'),
        OrderStatus.newOrder => '',
      };

  String source(OrderSource s) => switch (s) {
        OrderSource.tableQr => _t('QR តុ', 'Table QR'),
        OrderSource.staff => _t('បុគ្គលិក', 'Staff'),
        OrderSource.online => _t('អនឡាញ', 'Online'),
        OrderSource.telegram => _t('Telegram', 'Telegram'),
      };

  String get newTelegramOrderBanner =>
      _t('ការកុម្ម៉ង់ថ្មីតាម Telegram', 'New Telegram order');

  String get rejectQ => _t('បដិសេធការកុម្ម៉ង់នេះ?', 'Reject this order?');
  String get cancelQ => _t('បោះបង់ការកុម្ម៉ង់នេះ?', 'Cancel this order?');
  String get noSaleRecorded => _t('នឹងមិនកត់ត្រាការលក់ទេ។',
      'No sale will be recorded.');
  String get history => _t('ប្រវត្តិ', 'History');

  // Payment
  String get takePayment => _t('គិតលុយ', 'Take payment');
  String get cash => _t('សាច់ប្រាក់', 'Cash');
  String get khqr => _t('KHQR / ធនាគារ', 'KHQR / bank');
  String get khqrHelp => _t(
      'សូមពិនិត្យថាប្រាក់ចូលគណនីក្នុងកម្មវិធីធនាគាររបស់អ្នក មុនពេលបញ្ជាក់។ រូបថតអេក្រង់មិនមែនជាភស្តុតាងទេ។',
      'Check the money arrived in your banking app before confirming. A screenshot is not proof of payment.');
  String get paymentReceived => _t('បានទទួលប្រាក់', 'Payment received');
  String get paid => _t('បានបង់', 'Paid');
  String get completedSale => _t('បានបញ្ចប់ និងកត់ត្រាការលក់',
      'Completed and recorded as a sale');
  String get notEnoughStockTitle => _t('ស្តុកមិនគ្រប់', 'Not enough stock');
  String notEnoughStockBody(String names) => _t(
      'ស្តុកមិនគ្រប់សម្រាប់៖ $names។ កត់ត្រាការលក់ដោយមិនកាត់ស្តុកទំនិញទាំងនេះទេ?',
      'Not enough stock for: $names. Record the sale without lowering stock for these?');
  String get recordAnyway => _t('កត់ត្រា', 'Record sale');
  String get paymentNotRecorded => _t(
      'មិនអាចកត់ត្រាការលក់បានទេ។ ការកុម្ម៉ង់នៅតែបើក — សូមព្យាយាមម្តងទៀត។',
      'Could not record the sale. The order is still open — please try again.');
  String saleNote(String ticket, String? tableName) => tableName == null
      ? _t('ម៉ឺនុយ $ticket', 'Menu order $ticket')
      : _t('ម៉ឺនុយ $ticket · តុ $tableName', 'Menu order $ticket · Table $tableName');

  // Kitchen
  String get kitchenEmpty => _t('គ្មានការកុម្ម៉ង់ត្រូវធ្វើទេ', 'Nothing to prepare');
  String get kitchenEmptyBody => _t(
      'ការកុម្ម៉ង់ដែលបានទទួលនឹងបង្ហាញនៅទីនេះ។',
      'Accepted orders will appear here.');
  String get showReady => _t('បង្ហាញដែលរួចរាល់', 'Show ready');

  // Errors
  String error(OrderException e) => switch (e.code) {
        OrderError.orderingClosed =>
          _t('ការកុម្ម៉ង់ត្រូវបានផ្អាក', 'Ordering is paused'),
        OrderError.emptyOrder =>
          _t('សូមបន្ថែមមុខម្ហូប', 'Add at least one item'),
        OrderError.tooManyLines =>
          _t('មុខម្ហូបច្រើនពេក', 'Too many items in one order'),
        OrderError.invalidQuantity =>
          _t('ចំនួនមិនត្រឹមត្រូវ (១–៩៩)', 'Quantity must be 1–99'),
        OrderError.itemNotFound => _t('មុខម្ហូបនេះលែងមានលើម៉ឺនុយ',
            'An item is no longer on the menu'),
        OrderError.itemUnavailable =>
          _t('មុខម្ហូបមួយអស់ហើយ', 'An item is sold out'),
        OrderError.optionMissing =>
          _t('សូមជ្រើសជម្រើសដែលចាំបាច់', 'Choose the required options'),
        OrderError.optionInvalid ||
        OrderError.tooManyOptions =>
          _t('ជម្រើសមិនត្រឹមត្រូវ', 'Some options are not valid'),
        OrderError.optionUnavailable =>
          _t('ជម្រើសមួយអស់ហើយ', 'An option is sold out'),
        OrderError.tableRequired ||
        OrderError.tableInvalid =>
          _t('កូដ QR តុមិនត្រឹមត្រូវ', 'Table code is not valid'),
        OrderError.tableInactive =>
          _t('តុនេះមិនទទួលការកុម្ម៉ង់ទេ', 'This table is not taking orders'),
        OrderError.rateLimited => _t('ការកុម្ម៉ង់ច្រើនពេក សូមរង់ចាំបន្តិច',
            'Too many orders, please wait a moment'),
        OrderError.noteTooLong =>
          _t('កំណត់សម្គាល់វែងពេក', 'Note is too long'),
        OrderError.invalidKey ||
        OrderError.invalidTransition =>
          _t('មិនអាចធ្វើបានទេ សូមព្យាយាមម្តងទៀត',
              'That can\'t be done, please try again'),
        OrderError.notEnoughStock => notEnoughStockTitle,
      };

  String get networkError => _t(
      'មិនអាចភ្ជាប់ទៅម៉ាស៊ីនមេបានទេ សូមពិនិត្យការតភ្ជាប់អ៊ីនធឺណិត',
      'Could not reach the server. Check your internet connection.');
  String get authError => _t(
      'ការចូលគណនីផុតកំណត់ សូមចូលម្តងទៀតក្នុងការកំណត់',
      'Sign-in expired — please sign in again in Settings');
  String get menuNotPublishedError => _t(
      'ម៉ឺនុយមិនទាន់បានផ្សព្វផ្សាយទេ សូមផ្សព្វផ្សាយក្នុងការកំណត់',
      'Menu is not published yet — publish in Settings');
  String get shopNotFoundError => _t('រកមិនឃើញហាងទេ', 'Shop not found');
  String get invalidMenuError =>
      _t('ទិន្នន័យម៉ឺនុយមិនត្រឹមត្រូវ', 'Menu data is invalid');
  String get unknownServerError => _t(
      'មានបញ្ហាម៉ាស៊ីនមេ សូមព្យាយាមម្តងទៀត',
      'Server error, please try again');

  // Webhook integration
  String get webhookSettings => _t('ការបញ្ជូន Webhook', 'Webhook integration');
  String get webhookUrl => _t('អាសយដ្ឋាន Webhook', 'Webhook URL');
  String get webhookHelp => _t(
      'ផ្ញើព័ត៌មានការកុម្ម៉ង់ (JSON) ភ្លាមៗទៅកាន់ប្រព័ន្ធខាងក្រៅ ដូចជា Telegram bot ឬម៉ាស៊ីនព្រីន។',
      'Send order JSON instantly to external systems like Telegram bots or printers.');
  String get testWebhook => _t('សាកល្បង Webhook', 'Test webhook');
  String get testingWebhook => _t('កំពុងសាកល្បង…', 'Testing…');
  String get webhookTestSuccess =>
      _t('Webhook ដំណើរការបានជោគជ័យ', 'Webhook test succeeded');
  String webhookTestFailed(String detail) => _t(
      'ការសាកល្បង Webhook បរាជ័យ៖ $detail', 'Webhook test failed: $detail');
  String get invalidWebhookUrl => _t(
      'អាសយដ្ឋានត្រូវតែចាប់ផ្តើមដោយ http:// ឬ https://',
      'Address must start with http:// or https://');

  // Real-time banner & actions
  String get newQrOrderBanner => _t('ការកុម្ម៉ង់ QR ថ្មី', 'New QR order');
  String get newOnlineOrderBanner =>
      _t('ការកុម្ម៉ង់អនឡាញថ្មី', 'New online order');
  String get accept => _t('ទទួល', 'Accept');
  String get dismiss => _t('បិទ', 'Dismiss');

  String remoteError(RemoteError e) {
    for (final code in OrderError.values) {
      if (code.name == e.code) return error(OrderException(code));
    }
    return switch (e.code) {
      'network' => networkError,
      'auth' || 'notAuthorized' => authError,
      'menuNotPublished' => menuNotPublishedError,
      'shopNotFound' => shopNotFoundError,
      'invalidMenu' => invalidMenuError,
      'paymentMethodRequired' =>
        error(const OrderException(OrderError.invalidTransition)),
      _ => unknownServerError,
    };
  }

  String name(LocalText t) => t.of(km);
}

extension MenuContext on BuildContext {
  /// Menu strings that follow the app language. Use in build().
  MS get ms => MS(AppScope.watch(this).settings.isKhmer);

  /// Without subscribing. Use in callbacks.
  MS get msRead => MS(AppScope.read(this).settings.isKhmer);
}
