import 'dart:convert';
import 'dart:io';

import 'package:angkor_business/app_scope.dart';
import 'package:angkor_business/core/business_types.dart';
import 'package:angkor_business/core/services/kbi_order_bridge.dart';
import 'package:angkor_business/core/theme/angkor_theme.dart';
import 'package:angkor_business/data/store.dart';
import 'package:angkor_business/features/auth/auth_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Answers like the KBI server, without a network.
class FakeBridge extends KbiOrderBridge {
  KbiBridgeException? error;
  KbiAccount account = const KbiAccount(
    businessName: 'Sokha Café',
    businessNameKm: 'ហាងកាហ្វេ សុខា',
    businessType: 'restaurant',
    phone: '012 345 678',
  );
  Map<String, String?>? registered;
  int logIns = 0;
  bool disconnected = false;

  @override
  Future<void> load() async {}

  @override
  Future<KbiAccount> connect({
    required String serverUrl,
    required String email,
    required String password,
    String deviceName = 'KBI Mobile',
  }) async {
    logIns++;
    if (error != null) throw error!;
    return account;
  }

  @override
  Future<KbiAccount> register({
    required String serverUrl,
    required String businessName,
    required String businessType,
    required String ownerName,
    required String phone,
    required String email,
    required String password,
    required String languageCode,
    File? logo,
    String deviceName = 'KBI Mobile',
  }) async {
    if (error != null) throw error!;
    registered = {
      'business': businessName,
      'type': businessType,
      'name': ownerName,
      'phone': phone,
      'email': email,
      'lang': languageCode,
    };
    return account;
  }

  @override
  Future<void> disconnect() async => disconnected = true;
}

Finder k(String key) => find.byKey(ValueKey(key));

void main() {
  late FakeBridge bridge;
  setUp(() => bridge = FakeBridge());

  Future<BusinessStore> pump(
    WidgetTester tester, {
    AuthView view = AuthView.logIn,
    String lang = 'en',
    Size size = const Size(390, 844),
    void Function(BusinessStore)? prepare,
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final store = await BusinessStore.load(MemoryStorage());
    store.updateSettings(languageCode: lang);
    prepare?.call(store);
    await tester.pumpWidget(AppScope(
      store: store,
      child: MaterialApp(
        theme: AngkorTheme.themeFor(isKm: lang == 'km'),
        home: AuthScreen(view: view, bridge: bridge),
      ),
    ));
    await tester.pumpAndSettle();
    return store;
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.tap(k('auth_submit'));
    await tester.pumpAndSettle();
  }

  Future<void> toAccountStep(WidgetTester tester) async {
    await tester.enterText(k('auth_business'), 'Dara Salon');
    await tester.ensureVisible(k('type_salon'));
    await tester.tap(k('type_salon'));
    await submit(tester);
    await tester.enterText(k('auth_name'), 'Dara');
    await submit(tester);
  }

  testWidgets('sign-up walks Business, You, Account and saves the shop',
      (tester) async {
    final store = await pump(tester);
    await tester.tap(k('auth_switch'));
    await tester.pumpAndSettle();

    // Nothing is preselected: the owner must say what the business is.
    await submit(tester);
    expect(find.text('Required'), findsOneWidget);
    expect(find.text('Choose your business type'), findsOneWidget);

    await toAccountStep(tester);
    await tester.enterText(k('auth_email'), 'nope');
    await tester.enterText(k('auth_password'), 'short');
    await submit(tester);
    expect(find.text('Enter a valid email.'), findsOneWidget);
    expect(bridge.registered, isNull);

    await tester.enterText(k('auth_email'), 'dara@example.com');
    await tester.enterText(k('auth_password'), 'secret-pass-123');
    await submit(tester);

    expect(bridge.registered, {
      'business': 'Dara Salon',
      'type': 'salon',
      'name': 'Dara',
      'phone': '',
      'email': 'dara@example.com',
      'lang': 'en',
    });
    expect(store.settings.onboarded, isTrue);
    expect(store.settings.businessName, 'Dara Salon');
    expect(store.settings.businessType, 'salon');
    expect(store.settings.ownerName, 'Dara');
  });

  testWidgets('back keeps what was typed', (tester) async {
    await pump(tester, view: AuthView.signUp);
    await toAccountStep(tester);
    await tester.tap(k('auth_back'));
    await tester.pumpAndSettle();
    expect(find.text('Dara'), findsOneWidget);
    await tester.tap(k('auth_back'));
    await tester.pumpAndSettle();
    expect(find.text('Dara Salon'), findsOneWidget);
  });

  testWidgets('a taken email offers log in and keeps the email',
      (tester) async {
    final store = await pump(tester, view: AuthView.signUp);
    await toAccountStep(tester);
    await tester.enterText(k('auth_email'), 'dara@example.com');
    await tester.enterText(k('auth_password'), 'secret-pass-123');
    bridge.error = const KbiBridgeException('x',
        statusCode: 422, code: 'email_taken');
    await submit(tester);
    expect(k('auth_error'), findsOneWidget);
    expect(store.settings.onboarded, isFalse);

    await tester.tap(k('auth_switch'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('dara@example.com'), findsOneWidget);
  });

  testWidgets('without internet a new shop can still start on this phone',
      (tester) async {
    final store = await pump(tester, view: AuthView.signUp);
    await toAccountStep(tester);
    await tester.enterText(k('auth_email'), 'dara@example.com');
    await tester.enterText(k('auth_password'), 'secret-pass-123');
    bridge.error = const KbiBridgeException('Network error');
    await submit(tester);
    expect(find.text("Can't reach KBI. Check your internet."), findsOneWidget);

    await tester.tap(k('auth_skip'));
    await tester.pumpAndSettle();
    expect(store.settings.onboarded, isTrue);
    expect(store.settings.businessType, 'salon');
    expect(bridge.registered, isNull);
  });

  testWidgets('log in explains a wrong password, then opens the shop',
      (tester) async {
    final store = await pump(tester, lang: 'km');
    await tester.enterText(k('auth_email'), 'sokha@example.com');
    await tester.enterText(k('auth_password'), 'wrong');
    bridge.error = const KbiBridgeException('x', statusCode: 422);
    await submit(tester);
    expect(find.text('អ៊ីមែល ឬពាក្យសម្ងាត់មិនត្រឹមត្រូវ។'), findsOneWidget);
    expect(store.settings.onboarded, isFalse);

    bridge.error = null;
    await submit(tester);
    expect(bridge.logIns, 2);
    expect(store.settings.onboarded, isTrue);
    expect(store.settings.businessName, 'ហាងកាហ្វេ សុខា');
    expect(store.settings.businessType, 'restaurant');
  });

  testWidgets('log in never overwrites a shop already on the phone',
      (tester) async {
    final store = await pump(tester, prepare: (s) {
      s.completeOnboarding(
        businessName: 'My Mart',
        languageCode: 'en',
        businessType: 'Mini-mart',
      );
    });
    await tester.enterText(k('auth_email'), 'sokha@example.com');
    await tester.enterText(k('auth_password'), 'secret-pass-123');
    await submit(tester);
    expect(store.settings.businessName, 'My Mart');
    expect(store.settings.businessType, 'Mini-mart');
    expect(store.settings.shopPhone, '012 345 678');
  });

  testWidgets('an account without a business is signed out again',
      (tester) async {
    final store = await pump(tester);
    bridge.account = const KbiAccount(businessName: '');
    await tester.enterText(k('auth_email'), 'admin@example.com');
    await tester.enterText(k('auth_password'), 'secret-pass-123');
    await submit(tester);
    expect(find.text('This account has no business yet.'), findsOneWidget);
    expect(bridge.disconnected, isTrue);
    expect(store.settings.onboarded, isFalse);
  });

  testWidgets('every step fits a small phone in both languages, large text too',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final lang in ['en', 'km']) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester,
          view: AuthView.signUp, lang: lang, size: const Size(320, 568));
      expect(tester.takeException(), isNull);
      await toAccountStep(tester);
      expect(k('auth_email'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  test('business types are the same as on the web platform', () {
    final seeder =
        File('kbi/database/seeders/ReferenceDataSeeder.php').readAsStringSync();
    final block = seeder.substring(
      seeder.indexOf(r'$types = ['),
      seeder.indexOf(r'foreach ($types'),
    );
    final web = RegExp(r"\['(\w+)', '([^']+)', '([^']+)', \[")
        .allMatches(block)
        .map((m) => [m[1], m[2], m[3]])
        .toList();
    expect(web, [
      for (final t in BusinessType.all) [t.key, t.en, t.km],
    ]);
  });

  test('typed business types are saved as keys, own words stay', () {
    expect(BusinessType.toSaved(' beauty salon '), 'salon');
    expect(BusinessType.toSaved('ហាងលក់រាយ'), 'retail');
    expect(BusinessType.toSaved('Mini-mart'), 'Mini-mart');
    expect(BusinessType.display('salon', isKm: false), 'Beauty salon');
    expect(BusinessType.display('Mini-mart', isKm: true), 'Mini-mart');
  });

  group('server connection', () {
    late HttpServer server;
    late Directory dir;
    HttpOverrides? overrides;

    setUp(() async {
      // The widget tests above install a client that blocks real requests.
      overrides = HttpOverrides.current;
      HttpOverrides.global = null;
      SharedPreferences.setMockInitialValues({});
      dir = Directory.systemTemp.createTempSync('kbi_auth');
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    });
    tearDown(() async {
      await server.close(force: true);
      dir.deleteSync(recursive: true);
      HttpOverrides.global = overrides;
    });

    test('register uploads Khmer text and the logo, and starts a session',
        () async {
      final bodies = <String>[];
      server.listen((req) async {
        final bytes = await req.fold<List<int>>([], (a, b) => a..addAll(b));
        if (req.uri.path == '/api/mobile/register') {
          expect(req.headers.contentType!.mimeType, 'multipart/form-data');
          bodies.add(utf8.decode(bytes, allowMalformed: true));
        }
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({
          'token': 'abc',
          'user': {'email': 'dara@example.com'},
          'active_business_id': 7,
          'businesses': [
            {'id': 7, 'name': 'ហាង ដារ៉ា', 'type': 'salon', 'logo_url': null},
          ],
        }));
        await req.response.close();
      });
      final logo = File('${dir.path}/l.jpg')
        ..writeAsBytesSync([0xFF, 0xD8, ...List.filled(40, 65)]);

      final b = KbiOrderBridge(pollEvery: const Duration(hours: 1));
      addTearDown(b.dispose);
      final account = await b.register(
        serverUrl: 'http://127.0.0.1:${server.port}',
        businessName: 'ហាង ដារ៉ា',
        businessType: 'salon',
        ownerName: 'Dara',
        phone: '',
        email: 'dara@example.com',
        password: 'secret-pass-123',
        languageCode: 'km',
        logo: logo,
      );

      expect(account.businessType, 'salon');
      expect(b.isConnected, isTrue);
      expect(b.businessId, 7);
      expect(bodies.single, contains('name="business_name"\r\n\r\nហាង ដារ៉ា\r\n'));
      expect(bodies.single, contains('name="logo"; filename="logo.jpg"'));
    });

    test('server refusals carry their code and fields', () async {
      server.listen((req) async {
        await req.drain<void>();
        req.response.statusCode = 422;
        req.response.write(jsonEncode({
          'message': 'x',
          'code': 'email_taken',
          'errors': {
            'email': ['x'],
          },
        }));
        await req.response.close();
      });
      final b = KbiOrderBridge();
      addTearDown(b.dispose);
      await expectLater(
        b.connect(
          serverUrl: 'http://127.0.0.1:${server.port}',
          email: 'a@b.co',
          password: 'x',
        ),
        throwsA(isA<KbiBridgeException>()
            .having((e) => e.code, 'code', 'email_taken')
            .having((e) => e.fields, 'fields', {'email'})
            .having((e) => e.statusCode, 'status', 422)),
      );
      expect(b.isConnected, isFalse);
    });

    test('a chosen server address survives a restart', () async {
      final a = KbiOrderBridge();
      addTearDown(a.dispose);
      expect(await a.setServerUrl('  '), isFalse);
      expect(await a.setServerUrl('kbi.example.com/'), isTrue);
      final b = KbiOrderBridge();
      addTearDown(b.dispose);
      await b.load();
      expect(b.serverUrl, 'https://kbi.example.com');
    });
  });
}
