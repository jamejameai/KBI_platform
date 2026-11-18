import 'package:angkor_business/core/money.dart';
import 'package:angkor_business/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('riel to cents rounds correctly', () {
    expect(Money.khrToCents(4000, 4000), 100);
    expect(Money.khrToCents(1000, 4000), 25);
    expect(Money.khrToCents(100, 4100), 2); // 2.439 → 2
    expect(Money.khrToCents(62, 4000), 2); // 1.55 → 2
    expect(Money.khrToCents(100000, 4100), 2439); // 24.39
  });

  test('cents to riel rounds to 100 riel', () {
    expect(Money.centsToKhr(100, 4000), 4000);
    expect(Money.centsToKhr(2439, 4100), 100000);
    expect(Money.centsToKhr(1, 4100), 0);
  });

  test('parseMinor', () {
    expect(Money.parseMinor('12.5', Currency.usd), 1250);
    expect(Money.parseMinor('12.05', Currency.usd), 1205);
    expect(Money.parseMinor('1,250', Currency.usd), 125000);
    expect(Money.parseMinor('១២', Currency.usd), 1200);
    expect(Money.parseMinor('12.345', Currency.usd), isNull);
    expect(Money.parseMinor('0', Currency.usd), isNull);
    expect(Money.parseMinor('abc', Currency.usd), isNull);
    expect(Money.parseMinor('', Currency.usd), isNull);
    expect(Money.parseMinor('10,000', Currency.khr), 10000);
    expect(Money.parseMinor('10000.5', Currency.khr), isNull);
  });

  test('formatting', () {
    expect(Money.usd(123450), '\$1,234.50');
    expect(Money.usd(-1200), '-\$12.00');
    expect(Money.usd(5), '\$0.05');
    expect(Money.usdShort(123400), '\$1,234');
    expect(Money.usdShort(1250), '\$12.50');
    expect(Money.khr(1000000), '1,000,000៛');
    expect(Money.toInput(1250), '12.50');
    expect(Money.toInput(1200), '12');
  });
}
