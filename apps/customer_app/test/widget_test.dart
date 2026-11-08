import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:customer_app/src/app.dart';

void main() {
  testWidgets('Customer app renders splash screen then home screen', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: CustomerApp(),
      ),
    );

    // 1. Verify ANGKOR brand logo & uppercase tagline on Splash screen
    expect(find.text('ANGKOR'), findsOneWidget);
    expect(find.text('CAMBODIA, CONNECTED.'), findsOneWidget);

    // 2. Advance time past splash timer (1800ms)
    await tester.pumpAndSettle(const Duration(milliseconds: 2000));

    // 3. Verify Customer Home screen renders Explore Cambodia header & services
    expect(find.text('រុករកកម្ពុជា'), findsOneWidget);
    expect(find.text('ដឹកជញ្ជូន'), findsOneWidget);
  });
}
