import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:customer_app/src/app.dart';

void main() {
  testWidgets('Customer app renders home screen with title', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: CustomerApp(),
      ),
    );

    // Verify header and delivery label render properly
    expect(find.text('BKK1, Street 310, Phnom Penh'), findsOneWidget);
  });
}
