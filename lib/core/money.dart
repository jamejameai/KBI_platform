import '../data/models.dart';

/// Money helpers. All maths is done on integers to avoid rounding mistakes.
class Money {
  Money._();

  /// Converts riel to US cents at [khrPerUsd] riel per dollar (rounded).
  static int khrToCents(int riel, int khrPerUsd) {
    if (khrPerUsd <= 0) return 0;
    // round(riel * 100 / rate) using integers only (half rounds up).
    return (riel * 200 + khrPerUsd) ~/ (khrPerUsd * 2);
  }

  /// Converts US cents to riel, rounded to the nearest 100 riel (how prices
  /// are normally quoted in Cambodia).
  static int centsToKhr(int cents, int khrPerUsd) {
    final riel = cents * khrPerUsd; // riel * 100
    return ((riel + 5000) ~/ 10000) * 100;
  }

  /// Normalised US cents for an amount entered in [currency].
  static int toCents(int originalMinor, Currency currency, int khrPerUsd) =>
      currency == Currency.usd
          ? originalMinor
          : khrToCents(originalMinor, khrPerUsd);

  /// Parses text typed by the owner into minor units.
  /// USD: "12.5" → 1250 cents. KHR: "10,000" → 10000 riel.
  /// Returns null when the text is not a valid positive amount.
  static int? parseMinor(String input, Currency currency) {
    final s = toLatinDigits(input)
        .replaceAll(',', '')
        .replaceAll(' ', '')
        .replaceAll(r'$', '')
        .replaceAll('៛', '')
        .trim();
    if (s.isEmpty) return null;
    final match = RegExp(r'^(\d{1,12})(?:\.(\d*))?$').firstMatch(s);
    if (match == null) return null;
    final whole = int.parse(match.group(1)!);
    final frac = match.group(2) ?? '';
    int value;
    if (currency == Currency.usd) {
      if (frac.length > 2) return null;
      final cents = frac.isEmpty ? 0 : int.parse(frac.padRight(2, '0'));
      value = whole * 100 + cents;
    } else {
      if (frac.isNotEmpty && int.parse(frac) != 0) return null;
      value = whole;
    }
    return value > 0 ? value : null;
  }

  static const _khmerDigits = '០១២៣៤៥៦៧៨៩';

  /// Replaces Khmer digits (០-៩) with Latin digits (0-9).
  static String toLatinDigits(String input) {
    final buf = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final i = _khmerDigits.indexOf(ch);
      buf.write(i >= 0 ? i.toString() : ch);
    }
    return buf.toString();
  }

  static String _group(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  /// $1,234.50 — negative values as -$12.00.
  static String usd(int cents) {
    final abs = cents.abs();
    final text =
        '\$${_group(abs ~/ 100)}.${(abs % 100).toString().padLeft(2, '0')}';
    return cents < 0 ? '-$text' : text;
  }

  /// Compact form for tight spaces: $1,234 / $12.50
  static String usdShort(int cents) {
    final abs = cents.abs();
    final text = abs % 100 == 0 ? '\$${_group(abs ~/ 100)}' : usd(abs);
    return cents < 0 ? '-$text' : text;
  }

  /// 100,000៛
  static String khr(int riel) {
    final text = '${_group(riel.abs())}៛';
    return riel < 0 ? '-$text' : text;
  }

  /// The amount exactly as the owner entered it.
  static String original(Txn t) => t.currency == Currency.usd
      ? usd(t.originalMinor)
      : khr(t.originalMinor);

  /// Text for an input field (no symbol): 1250 cents → "12.50", 1200 → "12".
  static String toInput(int cents) => cents % 100 == 0
      ? '${cents ~/ 100}'
      : '${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';
}
