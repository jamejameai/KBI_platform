import 'package:angkor_business/app.dart';
import 'package:angkor_business/app_scope.dart';
import 'package:angkor_business/core/constants/developer_profile.dart';
import 'package:angkor_business/core/services/ai_config.dart';
import 'package:angkor_business/core/services/groq_client.dart';
import 'package:angkor_business/data/models.dart';
import 'package:angkor_business/data/store.dart';
import 'package:angkor_business/features/assistant/assistant_screen.dart';
import 'package:angkor_business/features/more/ai_settings_screen.dart';
import 'package:angkor_business/features/more/shop_info_screen.dart';
import 'package:angkor_business/features/shell/shell.dart';
import 'package:angkor_business/logic/angkor_ai_service.dart';
import 'package:angkor_business/logic/assistant.dart';
import 'package:angkor_business/logic/shop_context_builder.dart';
import 'package:angkor_business/menu/menu_models.dart';
import 'package:angkor_business/menu/menu_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeGroqClient implements AiChatClient {
  _FakeGroqClient({
    this.replyText = 'Mocked Angkor AI reply',
    this.error,
    this.failModels = const {},
  });

  final String replyText;
  final Exception? error;
  final Set<String> failModels;
  List<AiChatMessage> lastMessages = const [];
  String lastModel = '';
  String lastApiKey = '';
  final List<String> triedModels = [];

  @override
  Future<String> complete({
    required String apiKey,
    required String model,
    required List<AiChatMessage> messages,
    double temperature = 0.55,
    int maxCompletionTokens = 1200,
  }) async {
    lastApiKey = apiKey;
    lastModel = model;
    lastMessages = messages;
    triedModels.add(model);
    if (error != null) throw error!;
    if (failModels.contains(model)) {
      throw const AiChatException('rateLimit', 'TPM limit');
    }
    return replyText;
  }

  @override
  Future<List<String>> listModels(String apiKey) async =>
      const ['qwen/qwen3.8-27b', 'openai/gpt-oss-120b'];
}

void main() {
  final now = DateTime(2026, 11, 17, 15, 30);

  test('ShopContextBuilder captures owner info, notes, stock, prices, debts & menu',
      () async {
    final store = await BusinessStore.load(MemoryStorage(), clock: () => now);
    store.completeOnboarding(businessName: 'Angkor Cafe', languageCode: 'en');
    store.updateSettings(
      ownerName: 'Dara',
      businessType: 'Coffee & Bakery',
      shopPhone: '012999888',
      shopAddress: 'Street 240, Phnom Penh',
      shopHours: '07:00 - 20:00',
      ownerNotes: 'Happy hour 2-4pm: 10% off iced latte.',
    );
    final sup = store.saveSupplier(
        name: 'Kampot Beans Co', phone: '099111222', supplies: 'Coffee beans');
    final prod = store.saveProduct(
      name: 'Iced Latte',
      unit: 'cup',
      stock: 4,
      lowStockAt: 5,
      priceCents: 250,
      costCents: 90,
      supplierId: sup.id,
    );
    store.addTxn(
      type: TxnType.sale,
      originalMinor: 1500,
      currency: Currency.usd,
      note: 'Morning bulk order',
    );
    store.addCustomer(
      name: 'Bopha',
      phone: '017333444',
      initialDebtCents: 750,
      note: 'Coffee beans bag',
    );

    final menu = await MenuStore.load(MemoryStorage(), clock: () => now);
    final cat = menu.saveCategory(name: const LocalText(km: 'កាហ្វេ', en: 'Coffee'));
    menu.saveItem(
      categoryId: cat.id,
      name: const LocalText(km: 'ឡាតេទឹកកក', en: 'Iced Latte'),
      description: const LocalText(en: 'Double shot arabica'),
      priceCents: 250,
      productId: prod.id,
    );

    final ctx = ShopContextBuilder.build(
      store: store,
      menuStore: menu,
      now: now,
    );
    expect(ctx, contains('Angkor Cafe'));
    expect(ctx, contains('Dara'));
    expect(ctx, contains('Happy hour 2-4pm: 10% off iced latte.'));
    expect(ctx, contains('Iced Latte'));
    expect(ctx, contains('LOW(<=5)'));
    expect(ctx, contains('Morning bulk order'));
    expect(ctx, contains('Bopha'));
    expect(ctx, contains('Coffee beans bag'));
    expect(ctx, contains('Kampot Beans Co'));
    expect(ctx, contains('Double shot arabica'));
  });

  test('AngkorAiService calls Groq with shop context and falls back offline on error',
      () async {
    final store = await BusinessStore.load(MemoryStorage(), clock: () => now);
    store.completeOnboarding(businessName: 'Dara Mart', languageCode: 'en');
    store.addTxn(
      type: TxnType.sale,
      originalMinor: 10000,
      currency: Currency.usd,
    );
    final config = AiConfig(
      customApiKey: 'gsk_test_12345',
      customModel: 'openai/gpt-oss-120b',
      persist: false,
    );
    final fake = _FakeGroqClient(replyText: 'Today you made **\$100.00**!');
    final service = AngkorAiService(client: fake, config: config);

    final r1 = await service.reply(
      'How did I do today?',
      store: store,
      history: const [
        AngkorAiTurn(fromUser: true, text: 'Hi'),
        AngkorAiTurn(fromUser: false, text: 'Hello!'),
      ],
    );
    expect(r1.isOfflineFallback, isFalse);
    expect(r1.text, contains('\$100.00'));
    expect(fake.lastApiKey, 'gsk_test_12345');
    expect(fake.lastModel, 'openai/gpt-oss-120b');
    expect(fake.lastMessages.first.content, contains('Dara Mart'));
    expect(fake.lastMessages.length, 4); // system + 2 history + user

    // Network failure gracefully falls back to local Assistant.
    final offlineService = AngkorAiService(
      client: _FakeGroqClient(error: const AiChatException('network', 'offline')),
      config: config,
    );
    final r2 = await offlineService.reply(
      'How much did I sell today?',
      store: store,
      history: const [],
    );
    expect(r2.isOfflineFallback, isTrue);
    expect(r2.text, contains('\$100.00'));

    // Rate-limit on primary model automatically fails over to secondary Groq model.
    final failoverClient = _FakeGroqClient(
      replyText: 'Failover Groq answer!',
      failModels: {'openai/gpt-oss-120b'},
    );
    final failoverService = AngkorAiService(client: failoverClient, config: config);
    final r3 = await failoverService.reply(
      'Tell me a business tip',
      store: store,
      history: const [],
    );
    expect(r3.isOfflineFallback, isFalse);
    expect(r3.hasError, isFalse);
    expect(r3.text, 'Failover Groq answer!');
    expect(r3.modelUsed, 'openai/gpt-oss-20b');
    expect(failoverClient.triedModels, ['openai/gpt-oss-120b', 'openai/gpt-oss-20b']);

    // Rate-limit across all models surfaces retryable error rather than canned text.
    final allLimitedService = AngkorAiService(
      client: _FakeGroqClient(error: const AiChatException('rateLimit', 'TPM')),
      config: config,
    );
    final r4 = await allLimitedService.reply(
      'How is business?',
      store: store,
      history: const [],
    );
    expect(r4.isOfflineFallback, isFalse);
    expect(r4.hasError, isTrue);
    expect(r4.errorCode, 'rateLimit');
  });

  testWidgets(
      'AssistantScreen full reality flow: Sent -> Seen -> Typing -> Reply + Back to Home',
      (tester) async {
    final store = await BusinessStore.load(MemoryStorage(), clock: () => now);
    store.completeOnboarding(businessName: 'Angkor Shop', languageCode: 'en');
    store.addTxn(
      type: TxnType.sale,
      originalMinor: 25000,
      currency: Currency.usd,
    );
    final config = AiConfig(
      customApiKey: 'gsk_test_key',
      persist: false,
    );
    final fake = _FakeGroqClient(replyText: 'Great day! You sold **\$250.00**.');
    var backTapped = false;

    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(
          home: AssistantScreen(
            onBackToHome: () => backTapped = true,
            aiClientOverride: fake,
            aiConfigOverride: config,
            beatDuration: const Duration(milliseconds: 600),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'How did today go?');
    await tester.tap(find.byTooltip('Send'));
    await tester.pump();
    // Immediately Sent.
    expect(find.text('Sent'), findsOneWidget);

    // Mid-beat -> Seen.
    await tester.pump(const Duration(milliseconds: 240));
    expect(find.text('Seen'), findsOneWidget);

    // Typing indicator active.
    await tester.pump(const Duration(milliseconds: 180));
    expect(find.byKey(const Key('ai-typing-indicator')), findsOneWidget);

    // Beat completes -> Typing indicator disappears and AI reply appears.
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ai-typing-indicator')), findsNothing);
    expect(find.textContaining('\$250.00'), findsOneWidget);

    expect(find.byKey(const Key('back-to-home-floating-btn')), findsNothing);
    await tester.tap(find.byKey(const Key('assistant-back-btn')));
    expect(backTapped, isTrue);
  });

  testWidgets('Full shell: Assistant hides bottom nav & header Back restores Home',
      (tester) async {
    final store = await BusinessStore.load(MemoryStorage(), clock: () => now);
    store.completeOnboarding(businessName: 'Angkor Shop', languageCode: 'en');
    store.addTxn(
      type: TxnType.sale,
      originalMinor: 25000,
      currency: Currency.usd,
    );
    await tester.pumpWidget(AngkorBusinessApp(store: store, showSplash: false));
    await tester.pumpAndSettle();

    expect(find.byType(KbiBottomBar), findsOneWidget);
    await tester.tap(find.descendant(
      of: find.byType(KbiBottomBar),
      matching: find.text('AI'),
    ));
    await tester.pumpAndSettle();

    // Full screen: bottom KbiBottomBar is hidden; clean header Back is visible, no floating button.
    expect(find.byType(KbiBottomBar), findsNothing);
    expect(find.text('Angkor Intelligence'), findsWidgets);
    expect(find.byKey(const Key('back-to-home-floating-btn')), findsNothing);
    expect(find.byKey(const Key('assistant-back-btn')), findsOneWidget);

    await tester.tap(find.text('How much profit this month?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('\$250.00'), findsOneWidget);

    await tester.tap(find.byKey(const Key('assistant-back-btn')));
    await tester.pumpAndSettle();

    // Returned to Home: KbiBottomBar is restored.
    expect(find.byType(KbiBottomBar), findsOneWidget);
    expect(find.text("Today's profit"), findsOneWidget);
  });

  testWidgets('ShopInfoScreen saves owner details and notes into store',
      (tester) async {
    final storage = MemoryStorage();
    final store = await BusinessStore.load(storage, clock: () => now);
    store.completeOnboarding(businessName: 'Sokha Mart', languageCode: 'en');

    await tester.pumpWidget(
      AppScope(
        store: store,
        child: const MaterialApp(home: ShopInfoScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(1), 'Sokha');
    await tester.enterText(find.byType(TextFormField).at(2), 'Mini-mart');
    await tester.enterText(find.byType(TextFormField).at(6),
        'Always reserve 10kg rice for regular buyers.');
    final saveBtn = find.widgetWithText(ElevatedButton, 'Save');
    await tester.ensureVisible(saveBtn);
    await tester.pumpAndSettle();
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(store.settings.ownerName, 'Sokha');
    expect(store.settings.businessType, 'Mini-mart');
    expect(store.settings.ownerNotes,
        'Always reserve 10kg rice for regular buyers.');

    await store.flush();
    final reloaded = await BusinessStore.load(storage, clock: () => now);
    expect(reloaded.settings.ownerName, 'Sokha');
    expect(reloaded.settings.ownerNotes,
        'Always reserve 10kg rice for regular buyers.');
  });

  testWidgets('AiSettingsScreen tests Groq connection and updates key/model',
      (tester) async {
    final store = await BusinessStore.load(MemoryStorage(), clock: () => now);
    store.completeOnboarding(businessName: 'Shop', languageCode: 'en');
    final config = AiConfig(persist: false);
    final fake = _FakeGroqClient();

    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(
          home: AiSettingsScreen(
            configOverride: config,
            clientOverride: fake,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'gsk_new_key_9999');
    await tester.tap(find.text('Test connection'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Connected to Groq AI'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
    await tester.pumpAndSettle();
    expect(config.effectiveApiKey, 'gsk_new_key_9999');
    expect(config.maskedKey, 'gsk_••••9999');
  });

  test('AI is trained and fed with developer profile: Choeurn Tekchas (JJ)', () async {
    final store = await BusinessStore.load(MemoryStorage(), clock: () => now);
    store.completeOnboarding(businessName: 'JJ Store', languageCode: 'en');

    // 1. Grounded in ShopContextBuilder
    final ctx = ShopContextBuilder.build(store: store, now: now);
    expect(ctx, contains(DeveloperProfile.displayName));
    expect(ctx, contains(DeveloperProfile.role));

    // 2. Offline Assistant answers developer queries in English
    final ansEn1 = Assistant.answer('Who is the developer of this app?',
        txns: [], products: [], customers: [], suppliers: [], now: now);
    expect(ansEn1.text, contains(DeveloperProfile.displayName));
    expect(ansEn1.text, contains(DeveloperProfile.role));

    final ansEn2 = Assistant.answer('Who is JJ?',
        txns: [], products: [], customers: [], suppliers: [], now: now);
    expect(ansEn2.text, contains('Choeurn Tekchas (JJ)'));

    final ansEn3 = Assistant.answer('Who built this app?',
        txns: [], products: [], customers: [], suppliers: [], now: now);
    expect(ansEn3.text, contains('Choeurn Tekchas (JJ)'));

    // 3. Offline Assistant answers developer queries in Khmer
    final ansKm1 = Assistant.answer('តើនរណាជាអ្នកបង្កើតកម្មវិធីនេះ?',
        txns: [], products: [], customers: [], suppliers: [], now: now);
    expect(ansKm1.text, contains('ឈឿន តិកឆាស'));
    expect(ansKm1.text, contains('JJ'));
    expect(ansKm1.text, contains('វិស្វករសូហ្វវែរ'));

    final ansKm2 = Assistant.answer('JJ ជានរណា?',
        txns: [], products: [], customers: [], suppliers: [], now: now);
    expect(ansKm2.text, contains('ឈឿន តិកឆាស'));

    // 4. AngkorAiService feeds developer background into system prompt
    final fake = _FakeGroqClient(replyText: 'Choeurn Tekchas (JJ) built this app.');
    final config = AiConfig(customApiKey: 'gsk_test', persist: false);
    final service = AngkorAiService(client: fake, config: config);

    await service.reply('Who developed this app?', store: store, history: []);
    final systemMessage = fake.lastMessages.firstWhere((m) => m.role == AiChatRole.system);
    expect(systemMessage.content, contains('Choeurn Tekchas (JJ)'));
    expect(systemMessage.content, contains('Software Engineer'));
  });
}
