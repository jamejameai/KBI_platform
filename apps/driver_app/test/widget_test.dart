import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:driver_app/src/app.dart';

void main() {
  testWidgets('Driver app renders jobs screen with driver name and online status', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: DriverApp(),
      ),
    );

    // Verify driver ID and online status widget
    expect(find.text('បង សុខា (#DRV-102)'), findsOneWidget);
    expect(find.text('45,000 ៛ (\$11.25)'), findsOneWidget);
  });
}
